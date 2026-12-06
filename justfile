set dotenv-load

default:
    just --list

switch cmd="switch" *args="":
    #!/usr/bin/env sh
    set -e
    if [ "$(uname)" = "Darwin" ]; then
        # impure b/c the host configs read absolute paths under /Users
        cd macos && just switch {{ cmd }} {{ args }}
    else
        # Evaluate and build as robert, who can fetch private inputs over SSH.
        # --sudo uses sudo only to activate.
        bash -o pipefail -c 'nixos-rebuild {{ cmd }} --impure --sudo {{ args }} |& nom'
    fi

# Build locally, copy to HOST, and switch there with sudo.
[positional-arguments]
switch-remote host:
    nixos-rebuild switch --flake ".#$1" --impure --target-host "$1" --sudo

switch-debug:
    just switch switch --print-build-logs --verbose

# Deploy to the agent-fleet fleet hosts. Omit HOST for all hosts in agent-fleet/nix/fleet.json.
[working-directory: './agent-fleet']
agent-fleet-deploy host="":
    nix develop ..#agent-fleet -c just deploy {{ host }}

# Open a host's CLI Proxy API control panel through SSH.
[positional-arguments]
serve-cliproxyapi host:
    #!/usr/bin/env bash
    set -euo pipefail
    host=$1
    port=18317
    url="http://127.0.0.1:$port/management.html"
    ssh \
        -o ControlMaster=no \
        -o ControlPath=none \
        -o ExitOnForwardFailure=yes \
        -N -L "127.0.0.1:$port:127.0.0.1:8317" \
        -- "$host" &
    tunnel=$!
    trap 'kill "$tunnel" 2>/dev/null || true' EXIT
    if ! curl -sf --retry 30 --retry-connrefused --retry-delay 1 -o /dev/null "$url"; then
        echo "The control panel of $host did not answer on port $port." >&2
        echo "Another tunnel may already use that port." >&2
        exit 1
    fi
    if ! kill -0 "$tunnel" 2>/dev/null; then
        wait "$tunnel"
        exit 1
    fi
    echo "$host control panel: $url"
    echo "Sign in with the remote-management password from config.yaml."
    echo "Press Ctrl-C to close the tunnel."
    if command -v xdg-open >/dev/null; then
        xdg-open "$url" >/dev/null 2>&1 &
    elif command -v open >/dev/null; then
        open "$url" || true
    else
        echo "Found no browser opener. Open the address above yourself." >&2
    fi
    wait "$tunnel"

build-abort-on-warn:
    just switch build --option abort-on-warn --show-trace

update-moshi:
    nix shell --inputs-from . nixpkgs#curl -c ./custom/moshi-hook/update.sh

update-agent-browser:
    nix shell --inputs-from . nixpkgs#python3 -c python3 packages/agent-browser/update.py

update-linear-cli:
    nix shell --inputs-from . nixpkgs#curl nixpkgs#jq nixpkgs#gnused -c packages/linear-cli/update.sh

update-cf:
    nix shell --inputs-from . nixpkgs#curl nixpkgs#jq nixpkgs#gnused nixpkgs#nodejs nixpkgs#prefetch-npm-deps -c packages/cf/update.sh

update-ramp-cli:
    nix shell --inputs-from . nixpkgs#curl nixpkgs#gnused -c packages/ramp-cli/update.sh

# Pin a flake input of this platform's flake to its newest GitHub release.
update-release input:
    #!/usr/bin/env sh
    set -e
    flake_dir=.
    if [ "$(uname)" = "Darwin" ]; then
        flake_dir=macos
    fi
    nix shell --inputs-from . nixpkgs#python3 -c python3 scripts/update_flake_release.py "$flake_dir" {{input}}

# Worktrunk moves only if that release has the locked commit.
update-worktrunk: (update-release "worktrunk-nix")

update-mbx: (update-release "mr-boxington")

update-computer-use:
    nix develop .#computer-use -c nix-update --flake --use-github-releases computer-use-linux
    just check-computer-use

check-computer-use:
    nix develop .#computer-use -c shellcheck packages/computer-use-linux/separate.sh packages/computer-use-linux/session.sh
    nix build .#computer-use-linux .#computer-use-desktop --no-link

[positional-arguments]
test-computer-use *args:
    #!/usr/bin/env bash
    set -euo pipefail
    desktop_package=$(nix build .#computer-use-desktop --no-link --print-out-paths)
    host_bus_id=$(gdbus call --session --dest org.freedesktop.DBus --object-path /org/freedesktop/DBus --method org.freedesktop.DBus.GetId)
    check_state=$(mktemp -d)
    trap 'rm -rf -- "$check_state"' EXIT
    XDG_STATE_HOME="$check_state" nix develop .#computer-use -c "$desktop_package/bin/computer-use-separate" --run python3 "$HOME/workspace/packages/computer-use-linux/check-session.py" "$host_bus_id" "$@"

pair-moshi:
    @./custom/moshi-hook/pair.sh

# -=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-

[working-directory: './macos']
macos-switch:
    just switch

update-with-agent: update-with-claude

update-with-claude:
    claude --dangerously-skip-permissions --model opus --effort high \
      'I want you to run `just update-ai && just agent-fleet-deploy`. If you run into any issues, fix them and continue. Repeat until the update and deployments are successful. Should the host `tuxedo` be online, please also run `just switch-remote tuxedo` afterwards. Finally, give me a summary of what was updated and deployed, and any issues you encountered and how you resolved them. Include token usage and approximate cost of the run.'

update-with-codex:
    codex --yolo \
      -m gpt-6.1-sol \
      -c 'model_reasoning_effort="xhigh"' \
      exec 'I want you to run `just update-ai && just agent-fleet-deploy`. If you run into any issues, fix them and continue. Repeat until the update and deployments are successful. Should the host `tuxedo` be online, please also run `just switch-remote tuxedo` afterwards. Finally, give me a summary of what was updated and deployed, and any issues you encountered and how you resolved them. Include token usage and approximate cost of the run.'

check-codex-fork-cache:
    bash packages/codex/check-update.sh

update-ai:
    #!/usr/bin/env sh
    set -e

    root="$PWD"
    just update-linear-cli
    just update-cf
    just update-ramp-cli
    just update-worktrunk
    just update-mbx
    just update-release telegram-mcp
    updated_files="$root/packages/linear-cli/package.nix $root/packages/cf/package.nix $root/packages/cf/package-lock.json $root/packages/ramp-cli/package.nix"
    if [ "$(uname)" = "Darwin" ]; then
        cd macos
        set -- \
          all-my-agents \
          ast-outline \
          herdr-nix \
          skillshare-nix
        commit_message="macos: update ai"
    else
        # all-my-agents checks the harnesses and OmniSession and pushes them to
        # its main, which llm-agents and pkgs.omnisession follow here.
        just --justfile "$HOME/projects/ai/all-my-agents/justfile" update-harnesses
        set -- \
          ai-quotas \
          all-my-agents \
          ast-outline \
          herdr-nix \
          hex \
          skillshare-nix
        commit_message="linux: update ai"
    fi

    nix flake update "$@"
    just --justfile "$root/justfile" check-codex-fork-cache
    updated_files="$updated_files flake.nix flake.lock"
    if [ "$(uname)" != "Darwin" ]; then
        just update-agent-browser
        just update-computer-use
        # Pin the newest commit of the CLIProxyAPI dev branch.
        nix run --inputs-from . nixpkgs#nix-update -- --flake --version=branch=dev cliproxyapi
        # Pin the newest commit of the kondor main branch.
        nix run --inputs-from . nixpkgs#nix-update -- --flake --version=branch=main kondor
        # Pin the newest firefox-cli release, which has a signed extension.
        nix run --inputs-from . nixpkgs#nix-update -- --flake --use-github-releases --subpackage node_modules firefox-cli
        updated_files="$updated_files packages/agent-browser/package.nix packages/cliproxyapi/package.nix packages/computer-use-linux/package.nix packages/firefox-cli/package.nix packages/kondor/package.nix"
    fi
    if ! git diff --quiet HEAD -- $updated_files; then
        git add $updated_files
        # Commit only the updated files, so unrelated staged work stays staged.
        git commit -m "$commit_message" -- $updated_files
        cd "$root"
        just switch
        # Herdr's hooks, only where the agents run in Herdr panes: on the Macs.
        if [ "$(uname)" = "Darwin" ]; then
            ./scripts/herdr-install
        fi
    else
        cd "$root"
    fi

    skillshare sync --all
    # This also bootstraps missing host plugins.
    just --justfile "$HOME/projects/ai/lessismore/justfile" sync

    # The switch keeps the old herdr server running. Restart it when it runs a
    # different build than the installed one. This kills all panes, so it runs last.
    if [ "$(uname)" != "Darwin" ]; then
        running="$(readlink "/proc/$(systemctl --user show herdr.service -p MainPID --value)/exe" || true)"
        if [ "$running" != "$(readlink -f "$(command -v herdr)")" ]; then
            systemctl --user restart herdr.service
        fi
    fi

# stuff
#
# -=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-
# Update like this:
# # Update flake.lock
# nix flake update
# # Or replace only the specific input, such as home-manager:
# nix flake lock --update-input home-manager
# # Apply the updates
# sudo nixos-rebuild switch --flake .
up:
  nix flake update

# Update specific input
# usage: just upp i=home-manager
upp:
  nix flake lock --update-input $(i)

history:
  nix profile history --profile /nix/var/nix/profiles/system

repl:
  nix repl -f flake:nixpkgs

# then do :r
repll:
  nix repl -f repl.nix

clean:
  # remove all generations older than 7 days
  sudo nix profile wipe-history --profile /nix/var/nix/profiles/system  --older-than 7d

gc:
  # garbage collect all unused nix store entries
  sudo nix-collect-garbage --delete-old

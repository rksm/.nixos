#!/usr/bin/env bash
# Called after update-ai has written the candidate lock, before commit or switch.
set -euo pipefail
cd "$(dirname "$0")/../.."
files="$PWD/packages/codex"
pkgs=nixpkgs
if [[ $(uname -s) == Darwin ]]; then
  cd macos
  pkgs=nixpkgs-darwin
fi
echo "Checking Codex fork caching. For repairs see $files/README.org."
stock=$(nix build --inputs-from . llm-agents#codex --no-link --print-out-paths)
candidate=$(nix eval --raw .#codex.outPath)
if nix shell --inputs-from . "$pkgs#bun" -c bun "$files/check.mjs" "$stock/bin/codex"; then
  if [[ "$candidate" != "$stock" ]]; then
    echo "Stock Codex passed. Remove the patch for this version and rerun the check." >&2
    exit 1
  fi
else
  status=$?
  if [[ $status != 42 ]]; then
    echo "The stock check could not finish. Check the fixture before changing the patch." >&2
    exit 1
  fi
  if [[ "$candidate" == "$stock" ]]; then
    echo "Stock Codex still needs the patch. Restore or repair it and rerun the check." >&2
    exit 1
  fi
  nix build --no-link .#codex
  nix shell --inputs-from . "$pkgs#bun" -c bun "$files/check.mjs" "$candidate/bin/codex"
fi

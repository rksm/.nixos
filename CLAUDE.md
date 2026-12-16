# Overview

nixos configuration for the following systems:

at ./flake.nix:
- storm: My main workstation
- tuxedo: Laptop

at ./macos/flake.nix:
- airy: Macbook Air 2025

at ./agent-fleet/ (also built via ./flake.nix):
- agent-1, agent-2: persistent/burst review fleet (OpenTofu + NixOS)
- agent-3, agent-4, agent-5: on-demand Hyper workers (`just fleet start agent-3`)

# Deploying `all-my-agents` (`ama`)

Before adding a new host or changing `services.all-my-agents` on any desktop or fleet machine, read the deployment guide in [`~/projects/ai/all-my-agents/docs/deploying.md`](~/projects/ai/all-my-agents/docs/deploying.md).

Key requirements for every machine that runs `ama` agents:
- Import `inputs.all-my-agents.homeManagerModules.default` and enable the role switch in home-manager: `agents.enable = true` (headless worker), `routines.enable = true` (headless + routines), or `enable = true` (dashboard host), with `session = machine`. **Never** install `ama` only via `environment.systemPackages`: without the module switch, `ama-routine-tick.timer` is missing and `ama wait` will never fire.
- Set `users.users.<user>.linger = true`, `services.openssh.settings.MaxSessions = 64`, and `AMA_SESSION = <machine>`.
- Register the host under `machines:` in the dashboard config (`~/configs/all-my-agents/config.linux.yaml` and, if reachable, `config.macos.yaml`).
- After switching/installing, verify `loginctl show-user "$USER" -p Linger --value` is `yes`, `systemctl --user is-active ama-routine-tick.timer` is `active`, and `ama status` shows no `tick-timer-missing` warning.

# Commands

```shell
# Apply and switch the nixos configuration (either at ./ or ./macos/)
just switch

# Only build the configuration and apply it with the next build (at ./)
just switch build
```

# File structure

```
.
├── justfile
├── flake.nix
├── hosts
│   ├── storm
│   │   ├── default.nix
│   │   ├── hardware-configuration.nix
│   │   └── home.nix
│   └── tuxedo
│       ├── default.nix
│       ├── hardware-configuration.nix
│       ├── home.nix
│       └── nvidia-tuxedo.nix
├── macos
│   ├── flake.nix
│   ├── hosts
│   │   └── airy
│   │       ├── default.nix
│   │       ├── home
│   │       │   ├── default.nix
│   │       │   ├── devenv.nix
│   │       │   ├── devops.nix
│   │       │   └── rust.nix
│   │       └── packages.nix
│   └── justfile
├── packages                                 # vendored packages
│   └── awesome-tiles
└── shared
    ├── linux                                # nixos Linux configuration
    │   ├── audio-video-image-editing.nix
    │   ├── default.nix
    │   ├── docker.nix
    │   ├── fhs.nix
    │   ├── firefox.nix
    │   ├── gaming.nix
    │   ├── linux.nix
    │   ├── mullvad.nix
    │   ├── network.nix
    │   ├── nix-cache.nix
    │   ├── nvidia.nix
    │   ├── packages.nix
    │   ├── postgres.nix
    │   ├── printing.nix
    │   ├── ssh.nix
    │   ├── syncthing.nix
    │   ├── tailscale.nix
    │   ├── users.nix
    │   └── virtualization.nix
    ├── linux-home                             # home-manager configuration for linux
    │   ├── default.nix
    │   ├── devenv.nix
    │   ├── devops.nix
    │   ├── emacs.nix
    │   ├── gnome.nix
    │   ├── packages
    │   │   └── awesome-tiles.nix
    │   ├── packages.nix
    │   └── rust.nix
    └── secrets                                 # git crypt secrets
```

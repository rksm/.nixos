{
  description = "NixOS configuration";

  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs/nixos-26.05";
    nixpkgs-latest.url = "github:NixOS/nixpkgs/nixpkgs-unstable";
    nixpkgs-ai.url = "github:NixOS/nixpkgs/nixpkgs-unstable";

    disko = {
      url = "github:nix-community/disko";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    home-manager = {
      url = "github:nix-community/home-manager/release-26.05";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    nixpkgs-rksm.url = "github:rksm/nixpkgs-rksm";
    nixpkgs-rksm.inputs.nixpkgs.follows = "nixpkgs";

    tuxedo-nixos.url = "github:blitz/tuxedo-nixos";

    skillshare-nix.url = "github:hypervideo/skillshare-nix";
    ast-outline.url = "github:aeroxy/ast-outline";
    # The harnesses that all-my-agents checked: its lock pins them, and
    # just update-harnesses there moves them (just update-ai runs it).
    llm-agents.follows = "all-my-agents/llm-agents";
    herdr-nix.url = "github:rksm/herdr";
    # My fork with the GNOME Wayland delivery changes, checked out at
    # ~/projects/ai/hex. Push there, then `nix flake update hex`.
    hex.url = "github:rksm/hex";
    # Caramel-2 Linux PyTorch TTS port, checked out at ~/projects/ai/caramel-2-linux.
    # Push there, then `just update-ai` (or `nix flake update caramel-2-linux`).
    caramel-2-linux = {
      url = "github:rksm/caramel-2-linux";
      inputs.nixpkgs.follows = "nixpkgs-ai";
    };
    flux-reconciler.url = "github:rksm/flux-reconciler";
    # A release tag, or a main commit until a release contains it.
    # `just update-worktrunk` moves it forward.
    worktrunk-nix.url = "github:max-sixty/worktrunk/v0.85.1";
    telegram-mcp.url = "github:chigwell/telegram-mcp/v3.5.35";
    telegram-mcp.flake = false;
    mr-boxington.url = "github:jdx/mr-boxington/v2.2.0";
    mr-boxington.inputs.nixpkgs.follows = "nixpkgs";
    ai-quotas = {
      url = "github:rksm/ai-quotas";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    ai-talk = {
      url = "github:rksm/ai-talk";
      inputs.nixpkgs.follows = "nixpkgs-ai";
      inputs.caramel-2-linux.follows = "caramel-2-linux";
    };
    # A private repo, so fetch it over SSH with my GitHub key. It keeps its own
    # nixpkgs: the executable contains the Bun that its tests ran with.
    all-my-agents.url = "git+ssh://git@github.com/rksm/all-my-agents";
  };

  outputs =
    inputs@{
      self,
      ai-quotas,
      ast-outline,
      disko,
      flux-reconciler,
      herdr-nix,
      home-manager,
      llm-agents,
      nixpkgs,
      nixpkgs-ai,
      nixpkgs-latest,
      nixpkgs-rksm,
      skillshare-nix,
      tuxedo-nixos,
      worktrunk-nix,
      ...
    }:
    let
      system = "x86_64-linux";
      user = "robert";
      codex = import ./packages/codex/package.nix llm-agents.packages.${system}.codex;
      # The upstream module still uses the old NixOS driver option name.
      tuxedoModuleSource = nixpkgs.legacyPackages.${system}.applyPatches {
        name = "tuxedo-nixos";
        src = tuxedo-nixos;
        patches = [ ./patches/tuxedo-drivers-option.patch ];
      };
      fleet = builtins.fromJSON (builtins.readFile ./agent-fleet/nix/fleet.json);
      agent-browser =
        nixpkgs.legacyPackages.${system}.callPackage ./packages/agent-browser/package.nix
          { };
      cliproxyapi = nixpkgs.legacyPackages.${system}.callPackage ./packages/cliproxyapi/package.nix { };
      fastmail-cli = nixpkgs.legacyPackages.${system}.callPackage ./packages/fm/default.nix { };
      slackcli = nixpkgs.legacyPackages.${system}.callPackage ./packages/slackcli/default.nix { };
      linear-cli = nixpkgs.legacyPackages.${system}.callPackage ./packages/linear-cli/package.nix { };
      cf = nixpkgs.legacyPackages.${system}.callPackage ./packages/cf/package.nix { };
      ramp-cli = nixpkgs.legacyPackages.${system}.callPackage ./packages/ramp-cli/package.nix { };
      firefox-cli = nixpkgs.legacyPackages.${system}.callPackage ./packages/firefox-cli/package.nix { };
      kondor = nixpkgs.legacyPackages.${system}.callPackage ./packages/kondor/package.nix { };
      computer-use-linux =
        nixpkgs.legacyPackages.${system}.callPackage ./packages/computer-use-linux/package.nix
          { };
      computer-use-desktop =
        nixpkgs.legacyPackages.${system}.callPackage ./packages/computer-use-linux/desktop.nix
          {
            inherit computer-use-linux;
          };

      nixpkgsOverlay = _final: _prev: {
        latest = import nixpkgs-latest {
          inherit system;
          config.allowUnfree = true;
        };
        ai = import nixpkgs-ai {
          inherit system;
          config.allowUnfree = true;
        };
        rksm = import nixpkgs-rksm { inherit system nixpkgs; };
        tuxedo-control-center = tuxedo-nixos.packages.${system}.default;

        # Upstream's source filter drops src/installers/pi_extension.ts, which
        # the crate embeds with include_str!. Build from the full source.
        # lessismore: works around an upstream filter bug. Revisit when upstream keeps .ts files.
        ast-outline = ast-outline.packages.${system}.default.overrideAttrs { src = ast-outline; };
        llm-agents = llm-agents.packages.${system} // { inherit codex; };
        # Pinned and checked alongside the harnesses in all-my-agents (`just update-ai`).
        omnisession = inputs.all-my-agents.packages.${system}.omnisession;
        flux-reconciler = flux-reconciler.packages.${system}.default;
        worktrunk = worktrunk-nix.packages.${system}.default;
        ai-talk = inputs.ai-talk.packages.${system}.default;
        inherit
          agent-browser
          fastmail-cli
          slackcli
          linear-cli
          cf
          ramp-cli
          cliproxyapi
          computer-use-linux
          computer-use-desktop
          firefox-cli
          kondor
          ;
      };

      sharedModules = hostArgs: homeModule: [
        home-manager.nixosModules.home-manager
        {
          home-manager.backupFileExtension = "hm-backup";
          home-manager.overwriteBackup = true;
          home-manager.useGlobalPkgs = true;
          home-manager.useUserPackages = true;
          home-manager.sharedModules = [ ./shared/home/mr-boxington.nix ];
          home-manager.extraSpecialArgs = hostArgs // {
            isFleetHost = builtins.hasAttr hostArgs.machine fleet;
            nixosConfig = self.nixosConfigurations.${hostArgs.machine}.config;
          };
          home-manager.users.${user} = import homeModule;

          systemd.services."home-manager-${user}" = {
            wants = [ "network-online.target" ];
            after = [ "network-online.target" ];
          };
        }
        {
          nixpkgs.overlays = [
            nixpkgsOverlay
            ai-quotas.overlays.default
            skillshare-nix.overlays.default
            herdr-nix.overlays.default
          ];
        }
      ];

      mkSystem =
        {
          machine,
          homeModule,
          modules,
        }:
        let
          hostArgs = {
            inherit inputs user machine;
            isHyper = (fleet.${machine}.role or null) == "hyper";
          };
        in
        nixpkgs.lib.nixosSystem {
          inherit system;
          specialArgs = hostArgs;
          modules = modules ++ sharedModules hostArgs homeModule;
        };

      desktopMachines = [
        "storm"
        "tuxedo"
      ];
      desktopConfigurations = builtins.listToAttrs (
        map (machine: {
          name = machine;
          value = mkSystem {
            inherit machine;
            homeModule = ./hosts/${machine}/home.nix;
            modules = [
              ./hosts/${machine}
              (import "${tuxedoModuleSource}/nix/module.nix")
            ];
          };
        }) desktopMachines
      );

      fleetConfigurations = builtins.mapAttrs (
        machine: _:
        mkSystem {
          inherit machine;
          homeModule = ./agent-fleet/nix/home.nix;
          modules = [
            disko.nixosModules.disko
            ./agent-fleet/nix/disk-config.nix
            ./agent-fleet/nix/configuration.nix
            { networking.hostName = machine; }
          ];
        }
      ) fleet;
      agentFleetPackages = nixpkgs.legacyPackages.${system};

      cudaPackages = import nixpkgs-ai {
        inherit system;
        config = {
          allowUnfree = true;
          cudaSupport = true;
          nvidia.acceptLicense = true;
        };
      };
    in
    {
      nixosConfigurations = desktopConfigurations // fleetConfigurations;

      overlays.default = _final: _prev: {
        inherit computer-use-linux computer-use-desktop;
      };

      packages.${system} = {
        inherit codex;
        omnisession = inputs.all-my-agents.packages.${system}.omnisession;
        inherit
          agent-browser
          fastmail-cli
          slackcli
          linear-cli
          cf
          ramp-cli
          cliproxyapi
          computer-use-linux
          computer-use-desktop
          firefox-cli
          kondor
          ;
      };

      devShells.${system} = {
        computer-use = agentFleetPackages.mkShell {
          packages = with agentFleetPackages; [
            just
            nixfmt
            nix-update
            python3
            shellcheck
            vale
          ];
        };
        agent-fleet = agentFleetPackages.mkShell {
          packages = with agentFleetPackages; [
            git-crypt
            hcloud
            jq
            just
            nixfmt
            nixos-anywhere
            openssh
            opentofu
            python3
            rsync
            vale
          ];

          shellHook = ''
            repository_root="$(${agentFleetPackages.git}/bin/git rev-parse --show-toplevel)"
            umask 077
            for sensitive_file in \
              "$repository_root/shared/secrets/agent-fleet-ssh.key" \
              "$repository_root/agent-fleet/.env" \
              "$repository_root"/agent-fleet/terraform.tfstate*; do
              if [ -f "$sensitive_file" ]; then
                chmod 600 "$sensitive_file"
              fi
            done
          '';
        };

        cuda = cudaPackages.mkShell {
          packages = [
            (cudaPackages.python3.withPackages (pythonPackages: [
              pythonPackages.torch-bin
              pythonPackages.torchvision-bin
              pythonPackages.tensorflow-bin
            ]))
          ];
          shellHook = ''
            echo "CUDA dev shell ready. Run: python scripts/check-cuda.py"
          '';
        };
      };

      formatter.${system} = agentFleetPackages.nixfmt-tree;
    };
}

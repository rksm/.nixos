{
  description = "Nix for macOS configuration";

  # the nixConfig here only affects the flake itself, not the system configuration!
  nixConfig = {
    substituters = [
      "https://nix-community.cachix.org"
      "https://cache.nixos.org/"
      "https://cache.numtide.com"
    ];
    # extra-trusted-public-keys = [ "niks3.numtide.com-1:DTx8wZduET09hRmMtKdQDxNNthLQETkc/yaX7M4qK0g=" ];
  };

  inputs = {
    nixpkgs-darwin.url = "github:nixos/nixpkgs/nixpkgs-26.05-darwin";
    nixpkgs-latest.url = "github:nixos/nixpkgs/nixpkgs-unstable";
    darwin = {
      url = "github:lnl7/nix-darwin/nix-darwin-26.05";
      inputs.nixpkgs.follows = "nixpkgs-darwin";
    };

    home-manager = {
      url = "github:nix-community/home-manager/release-26.05";
      inputs.nixpkgs.follows = "nixpkgs-darwin";
    };

    attic.url = "github:zhaofengli/attic";
    attic.inputs.nixpkgs.follows = "nixpkgs-darwin";

    skillshare-nix.url = "github:hypervideo/skillshare-nix";
    ast-outline.url = "github:aeroxy/ast-outline";
    # The harnesses that all-my-agents checked: its lock pins them, and
    # just update-harnesses there moves them (just update-ai runs it).
    llm-agents.follows = "all-my-agents/llm-agents";
    herdr-nix.url = "github:rksm/herdr";
    # A private repo, so fetch it over SSH with my GitHub key. It keeps its own
    # nixpkgs: the executable contains the Bun that its tests ran with.
    all-my-agents.url = "git+ssh://git@github.com/rksm/all-my-agents";
    flux-reconciler.url = "github:rksm/flux-reconciler";
    # A release tag, or a main commit until a release contains it.
    # `just update-worktrunk` moves it forward.
    worktrunk-nix.url = "github:max-sixty/worktrunk/v0.83.0";
    telegram-mcp.url = "github:chigwell/telegram-mcp/v3.3.47";
    telegram-mcp.flake = false;
    mr-boxington.url = "github:jdx/mr-boxington/v1.31.0";
    mr-boxington.inputs.nixpkgs.follows = "nixpkgs-darwin";
  };

  outputs =
    inputs @ { self
    , nixpkgs-darwin
    , nixpkgs-latest
    , darwin
    , home-manager
    , attic
    , skillshare-nix
    , ast-outline
    , llm-agents
    , herdr-nix
    , flux-reconciler
    , worktrunk-nix
    , ...
    }:

    let
      user = "robert";
      codex = system: import ../packages/codex/package.nix llm-agents.packages.${system}.codex;
      machines = [
        {
          name = "airy";
          system = "aarch64-darwin";
        }
      ];

      darwinConfigurations = builtins.listToAttrs
        (map
          (machine:
            let
              overlays-nixpkgs = final: prev: {
                inherit (inputs.attic.packages.${machine.system}) attic attic-client attic-server;
                latest = import nixpkgs-latest { inherit (machine) system; config.allowUnfree = true; };
                # lessismore: stable cargo-release needs Rust 1.97. Revisit when stable Rust reaches 1.97.
                cargo-release = final.latest.cargo-release;
                # Upstream's source filter drops src/installers/pi_extension.ts, which
                # the crate embeds with include_str!. Build from the full source.
                # lessismore: works around an upstream filter bug. Revisit when upstream keeps .ts files.
                ast-outline = ast-outline.packages.${machine.system}.default.overrideAttrs { src = ast-outline; };
                llm-agents = llm-agents.packages.${machine.system} // { codex = codex machine.system; };
                # Pinned and checked alongside the harnesses in all-my-agents (`just update-ai`).
                omnisession = inputs.all-my-agents.packages.${machine.system}.omnisession;
                flux-reconciler = flux-reconciler.packages.${machine.system}.default;
                worktrunk = worktrunk-nix.packages.${machine.system}.default;
                agent-browser = final.callPackage ../packages/agent-browser/package.nix { };
                fastmail-cli = final.callPackage ../packages/fm/default.nix { };
                slackcli = final.callPackage ../packages/slackcli/default.nix { };
                linear-cli = final.callPackage ../packages/linear-cli/package.nix { };
                cf = final.callPackage ../packages/cf/package.nix { };
                ramp-cli = final.callPackage ../packages/ramp-cli/package.nix { };
                firefox-cli = final.callPackage ../packages/firefox-cli/package.nix { };
                kondor = final.callPackage ../packages/kondor/package.nix { };
              };
            in
            {
              name = machine.name;
              value = darwin.lib.darwinSystem {
                system = machine.system;
                specialArgs = { inherit inputs user; };
                modules = [
                  ./hosts/${machine.name}

                  home-manager.darwinModules.home-manager
                  {
                    home-manager.useGlobalPkgs = true;
                    home-manager.useUserPackages = true;
                    home-manager.extraSpecialArgs = {
                      inherit inputs user;
                      machine = machine.name;
                      isFleetHost = false;
                    };
                    home-manager.sharedModules = [
                      ../shared/home/mr-boxington.nix
                      ({ pkgs, ... }: {
                        # Herdr, where the Macs' agents run.
                        home.packages = [ pkgs.herdr ];
                      })
                    ];
                    home-manager.users.${user} = import ./hosts/${machine.name}/home;
                  }

                  ({ pkgs, ... }: {
                    nixpkgs.overlays = [
                      overlays-nixpkgs
                      skillshare-nix.overlays.default
                      herdr-nix.overlays.default
                    ];
                  })
                ];
              };

            })
          machines);
    in

    {
      inherit darwinConfigurations;
      packages.aarch64-darwin.codex = codex "aarch64-darwin";

      devShells.aarch64-darwin.default =
        let pkgs = nixpkgs-darwin.legacyPackages.aarch64-darwin;
        in pkgs.mkShell { packages = with pkgs; [ just nixfmt shellcheck vale ]; };
    };
}

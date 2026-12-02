{ config, pkgs, lib, user, inputs, ... }:

{
  imports = [
    ../../../herdr-skill.nix
    ../../../all-my-agents.nix
    ../../../../shared/home/agent-files.nix
    ../../../../shared/home/pi.nix
    # The Macs' agents run in Herdr panes.
    ../../../../shared/home/pi-herdr.nix
    ../../../moshi.nix
    ../../../../shared/home/agent-tools.nix
    ../../../../shared/home/cli-proxy-api.nix
    ./devenv.nix
    ./devops.nix
    ./rust.nix
  ];

  home.stateVersion = "25.05";

  # Copy the apps of home.packages, such as Ama and Emacs, into
  # ~/Applications/Home Manager Apps instead of linking them there: Spotlight
  # skips links into the Nix store.
  targets.darwin.copyApps.enable = true;
  targets.darwin.linkApps.enable = false;
  home.username = "${user}";
  home.homeDirectory = "/Users/${user}";

  home.file.".config/karabiner".source = config.lib.file.mkOutOfStoreSymlink /Users/${user}/configs/mac/karabiner;
  home.file.".config/herdr/config.toml".source = config.lib.file.mkOutOfStoreSymlink /Users/${user}/configs/herdr/config.toml;
  home.file.".config/fm".source = config.lib.file.mkOutOfStoreSymlink /Users/${user}/configs/ai/fm;
  home.file.".wezterm.lua".source = config.lib.file.mkOutOfStoreSymlink /Users/${user}/configs/.wezterm.lua;
  home.file.".gnupg".source = config.lib.file.mkOutOfStoreSymlink /Users/${user}/configs/.gnupg;
  home.file.".authinfo.gpg".source = config.lib.file.mkOutOfStoreSymlink /Users/${user}/configs/.authinfo.gpg;
  home.file.".aws".source = config.lib.file.mkOutOfStoreSymlink /Users/${user}/configs/.aws;
  home.file.".npmrc".source = config.lib.file.mkOutOfStoreSymlink /Users/${user}/configs/.npmrc;
  home.file.".style.yapf".source = config.lib.file.mkOutOfStoreSymlink /Users/${user}/configs/.style.yapf;
  home.file.".config/vale".source = config.lib.file.mkOutOfStoreSymlink /Users/${user}/configs/vale;

  home.file.".config/skillshare/config.yaml".source = config.lib.file.mkOutOfStoreSymlink /Users/${user}/projects/ai/skillshare/config.yaml;
  home.file.".config/skillshare/config.yaml".force = true;
  home.file.".codex/config.toml".source = config.lib.file.mkOutOfStoreSymlink /Users/${user}/configs/ai/codex/config.airy.toml;
  home.file.".codex/config.toml".force = true;
  home.file.".codex/AGENTS.md".source = config.lib.file.mkOutOfStoreSymlink /Users/${user}/configs/ai/codex/AGENTS.md;
  home.file.".codex/AGENTS.md".force = true;
  home.file."Library/Application Support/vale".source = config.lib.file.mkOutOfStoreSymlink /Users/${user}/configs/vale;
  home.file."Library/Application Support/vale".force = true;

  home.activation.linkClaudeSettings =
    lib.hm.dag.entryAfter [ "writeBoundary" ] ''
      $DRY_RUN_CMD mkdir -p "$HOME/.claude"
      $DRY_RUN_CMD ln -sfn "../configs/ai/claude/settings.airy.json" "/Users/${user}/.claude/settings.json"
      $DRY_RUN_CMD ln -sfn "../configs/ai/claude/CLAUDE.md" "/Users/${user}/.claude/CLAUDE.md"
    '';

}

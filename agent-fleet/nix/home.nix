{
  inputs,
  isHyper,
  lib,
  machine,
  pkgs,
  ...
}:
{
  imports = [
    ../../shared/home/cli-proxy-api.nix
    ../../shared/home/agent-files.nix
    inputs.all-my-agents.homeManagerModules.default
  ]
  ++ lib.optionals (!isHyper) [
    ../../shared/linux-home/command-line.nix
    ../../shared/home/pi.nix
    # The reviews run as agents in Herdr panes.
    ../../shared/home/pi-herdr.nix
  ];

  # All My Agents (`ama`, see ~/projects/ai/all-my-agents/docs/deploying.md):
  # Every fleet host must enable `agents.enable` (or `routines.enable`) in
  # home-manager so `ama` is on PATH, `linger` is checked, and
  # `ama-routine-tick.timer` runs each minute (`--waits-only` where routines are
  # off, so `ama wait` works on every worker). agent-1 also runs routines. No
  # dashboard runs on the fleet, so `enable` stays off.
  services.all-my-agents = {
    agents.enable = true;
    session = machine;
    routines.enable = machine == "agent-1";
  };

  # ama's config on agent-1 holds only what the routines' messages to Robert
  # need: the Telegram bot's token, which `just sync` of agent-fleet places,
  # the chat, and the dashboard's address for the links.
  xdg.configFile."all-my-agents/config.yaml" = lib.mkIf (machine == "agent-1") {
    text = ''
      routines:
        telegram:
          token-file: /etc/nixos/shared/secrets/telegram-roberts-ai-bot.key
          # Robert's private chat with the bot.
          chat: 6037271369
        dashboard: https://storm.taileff843.ts.net:8443
    '';
  };

  services.agent-files = {
    enable = !isHyper;
    bucket = "agent-files";
    environmentFile = "/etc/nixos/shared/secrets/agent-files-r2.env";
    directory = "/home/robert/projects/ai/.agent-files";
  };

  home = {
    username = "robert";
    homeDirectory = "/home/robert";
    stateVersion = "26.05";
    sessionVariables = {
      EDITOR = "emacs";
    }
    // lib.optionalAttrs (machine == "agent-2") {
      CARGO_HOME = "/mnt/agent-2-data/cargo-cache";
    };

    file.".emacs.d/init.el".source = ./emacs/init.el;
  };

  programs = {
    gh.settings.aliases.co = "pr checkout";

    # The disposable worker has no Syncthing tree for command-line.nix.
    gh.enable = lib.mkIf isHyper true;
    gh.gitCredentialHelper.enable = lib.mkIf isHyper true;
    git.enable = lib.mkIf isHyper true;
    direnv = lib.mkIf isHyper {
      enable = true;
      nix-direnv.enable = true;
    };
    fish.enable = lib.mkIf isHyper true;

    ssh = lib.mkIf (!isHyper) {
      enable = true;
      enableDefaultConfig = false;
      includes = [ "fleet-peers" ];
      settings."agent-2 agent-2.taileff843.ts.net" = {
        User = "robert";
        IdentityFile = "/etc/nixos/shared/secrets/agent-fleet-ssh.key";
        IdentitiesOnly = true;
        StrictHostKeyChecking = "accept-new";
      };
    };
  };

  home.packages =
    with pkgs;
    [
      emacs-nox
      omnisession
    ]
    ++ lib.optionals (!isHyper) [
      kondor
      kubectl
      latest.cargo-clean-all
      linear-cli
      slackcli
    ];
}

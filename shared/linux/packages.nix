{ config, pkgs, user, lib, ... }:
{

  # List packages installed in system profile. To search, run:
  # nix search wget

  environment.systemPackages = with pkgs; [
    # utils
    emacs
    git
    git-lfs
    git-filter-repo
    wget
    (curl.override { c-aresSupport = true; brotliSupport = true; })
    htop
    btop
    iotop
    iftop
    nmap
    killall
    xclip # for xclip -selection clipboard
    notify-desktop
    mutter # for gdctl

    # low priority so that we can to use trace from elsewhere
    (lib.lowPrio perf)
    config.boot.kernelPackages.tmon # thermal monitoring
    config.boot.kernelPackages.cpupower

    # system call monitoring
    strace # system call monitoring
    ltrace # library call monitoring
    lsof # list open files

    ripgrep
    fd
    aqbanking

    # The tab strip flag gives an installed web app tabs, such as
    # all-my-agents. allowScriptsToCloseWindows lets a page close its own
    # tab after a navigation, for the dashboard's C-x k; every site gets it.
    # See docs/keys.org in the all-my-agents repo.
    (pkgs.latest.google-chrome.override {
      commandLineArgs = "--enable-features=DesktopPWAsTabStrip --blink-settings=allowScriptsToCloseWindows=true";
    })

    pulseaudio
    easyeffects

    appimage-run
  ];

  programs.dconf.enable = true;

  programs._1password = {
    enable = true;
    package = pkgs.latest._1password-cli;
  };
  programs._1password-gui = {
    enable = true;
    polkitPolicyOwners = [ "${user}" ];
    package = pkgs.latest._1password-gui;
  };

  # for org-analyzer
  programs.java = { enable = true; };

  # some programs need SUID wrappers, can be configured further or are
  # started in user sessions.
  # programs.mtr.enable = true;

  programs.gnupg.agent.enable = true;

  fonts.packages = with pkgs; [
    hack-font
    fira-code
    fira-code-symbols
    ubuntu-classic
    monaspace
    jetbrains-mono
    et-book
    montserrat
    (iosevka-bin.override { variant = "Aile"; })
  ];


  # To build rust packages that in turn pull in / build binaries.
  # Project-specific libraries belong in the project's dev shell via
  # NIX_LD_LIBRARY_PATH (e.g. ~/projects/ai/freestyle/flake.nix), not here.
  programs.nix-ld.enable = true;
}

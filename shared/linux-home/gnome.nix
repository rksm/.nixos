{
  config,
  pkgs,
  lib,
  ...
}:

let
  gdctl = lib.getExe' pkgs.mutter "gdctl";
in
{
  home.packages = with pkgs; [
    dconf-editor
    gnomeExtensions.unite
    gnomeExtensions.hide-top-bar
    gnomeExtensions.appindicator
    gnomeExtensions.grand-theft-focus # make emacs focus when emacsclient is called

    # workaround for https://github.com/velitasali/gnome-shell-extension-awesome-tiles/issues/58
    # gnomeExtensions.awesome-tiles
    (pkgs.callPackage ./packages/awesome-tiles.nix { })

    # focused-window D-Bus bridge for Freestyle dictation
    # (synced from ~/projects/ai/freestyle via `just sync-gnome-extension`)
    (pkgs.callPackage ./packages/freestyle-focus-bridge.nix { })

    # music
    # rhythmbox
  ];

  dconf = {
    enable = true;
    settings = {
      "org/gnome/desktop/interface" = {
        toolkit-accessibility = true;
        # color-scheme = "prefer-dark";
      };

      "org/gnome/desktop/sound" = {
        allow-volume-above-100-percent = true;
      };

      "org/gnome/shell/keybindings" = {
        toggle-overview = [ "<Super>space" ];
        # unbind Super + N
        focus-active-notification = [ "" ];
        show-screenshot-ui = [ "<Shift><Super>4" ];
        show-screen-recording-ui = [ "<Shift><Super>5" ];
        switch-to-application-1 = [ ]; # free Super + 1
        switch-to-application-2 = [ ]; # free Super + 2
        switch-to-application-3 = [ ]; # free Super + 3
        switch-to-application-4 = [ ]; # free Super + 4
        switch-to-application-5 = [ ]; # free Super + 5
        switch-to-application-6 = [ ]; # free Super + 6
        switch-to-application-7 = [ ]; # free Super + 7
        switch-to-application-8 = [ ]; # free Super + 8
        switch-to-application-9 = [ ]; # free Super + 9
        toggle-application-view = [ "" ]; # unbind Super + A
        toggle-quick-settings = [ "" ]; # unbind Super + S
        toggle-message-tray = [ "" ]; # unbind Super + m, Super + v
      };

      "org/gnome/settings-daemon/plugins/media-keys" = {
        # area-screenshot = [ "<Alt><Super>4" ];
        # screencast = [ "<Alt><Super>5" ];
        custom-keybindings = [
          "/org/gnome/settings-daemon/plugins/media-keys/custom-keybindings/normcap/"
          "/org/gnome/settings-daemon/plugins/media-keys/custom-keybindings/display-dp-1/"
          "/org/gnome/settings-daemon/plugins/media-keys/custom-keybindings/display-dp-2/"
          "/org/gnome/settings-daemon/plugins/media-keys/custom-keybindings/display-both/"
        ];
        screensaver = [ "<Primary><Super>q" ];
        logout = [ ];
      };

      "org/gnome/settings-daemon/plugins/media-keys/custom-keybindings/normcap" = {
        name = "NormCap";
        command = lib.getExe pkgs.normcap;
        binding = "<Shift><Super>2";
      };

      "org/gnome/settings-daemon/plugins/media-keys/custom-keybindings/display-dp-1" = {
        name = "Use DP-1 only";
        command = "${gdctl} set --persistent --logical-monitor --primary --monitor DP-1 --scale 1.25";
        binding = "<Super>1";
      };

      "org/gnome/settings-daemon/plugins/media-keys/custom-keybindings/display-dp-2" = {
        name = "Use DP-2 only";
        command = "${gdctl} set --persistent --logical-monitor --primary --monitor DP-2 --scale 1.25";
        binding = "<Super>2";
      };

      "org/gnome/settings-daemon/plugins/media-keys/custom-keybindings/display-both" = {
        name = "Use both displays";
        command = "${gdctl} set --persistent --logical-monitor --primary --monitor DP-1 --scale 1.25 --logical-monitor --monitor DP-2 --scale 1.25 --right-of DP-1";
        binding = "<Super>0";
      };

      "org/gnome/desktop/peripherals/keyboard" = {
        numlock-state = lib.hm.gvariant.mkBoolean true;
        delay = lib.hm.gvariant.mkUint32 180;
        repeat-interval = lib.hm.gvariant.mkUint32 19;
      };

      "org/gnome/mutter" = {
        # disable Super key
        # dconf write /org/gnome/mutter/overlay-key "''"
        overlay-key = "";
      };

      "org/gnome/mutter/keybindings" = {
        switch-monitor = [ ];
      };

      "org/gnome/settings-daemon/plugins/power" = {
        power-button-action = "suspend";
        sleep-inactive-ac-timeout = 3600;
        sleep-inactive-ac-type = "nothing";
      };

      "org/gnome/desktop/session" = {
        idle-delay = lib.hm.gvariant.mkUint32 0;
      };

      "org/gnome/desktop/wm/keybindings" = {
        switch-windows = [ "<Alt>Tab" ];
        switch-windows-backward = [ "<Shift><Alt>Tab" ];
        switch-to-workspace-left = [ ]; # free ctrl+alt+left
        switch-to-workspace-right = [ ]; # free ctrl+alt+right
        switch-to-workspace-up = [ ]; # free ctrl+alt+up
        switch-to-workspace-down = [ ]; # free ctrl+alt+down
        move-to-workspace-left = [ ]; # free ctrl+alt+shift+left
        move-to-workspace-right = [ ]; # free ctrl+alt+shift+right
        move-to-workspace-up = [ ]; # free ctrl+alt+shift+up
        move-to-workspace-down = [ ]; # free ctrl+alt+shift+down
        switch-input-source = [ ];
        switch-input-source-backward = [ ];
      };

      "org/gnome/desktop/input-sources" = {
        xkb-options = [ "compose:caps" ];
      };

      # -=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-
      # gnome extensions

      "org/gnome/shell" = {
        enabled-extensions = [
          "awesome-tiles@velitasali.com"
          "unite@hardpixel.eu"
          "hidetopbar@mathieu.bidon.ca"
          "appindicatorsupport@rgcjonas.gmail.com"
          "grand-theft-focus@zalckos.github.com"
          "freestyle-focus-bridge@freestyle-voice.dev"
        ];
      };

      "org/gnome/shell/extensions/awesome-tiles" = {
        gap-size = 0;
        enable-inner-gaps = lib.hm.gvariant.mkBoolean false;
        shortcut-align-window-to-center = [ "<Control><Alt><Shift>KP_5" ];
        shortcut-decrease-gap-size = [ "<Control><Alt><Shift>KP_2" ];
        shortcut-tile-window-to-bottom = [ "<Control><Alt>KP_2" ];
        shortcut-tile-window-to-bottom-left = [ "<Control><Alt>KP_1" ];
        shortcut-tile-window-to-bottom-right = [ "<Control><Alt>KP_3" ];
        shortcut-tile-window-to-center = [ "<Control><Alt>KP_5" ];
        shortcut-tile-window-to-left = [ "<Control><Alt>KP_4" ];
        shortcut-tile-window-to-right = [ "<Control><Alt>KP_6" ];
        shortcut-tile-window-to-top = [ "<Control><Alt>KP_8" ];
        shortcut-tile-window-to-top-left = [ "<Control><Alt>KP_7" ];
        shortcut-tile-window-to-top-right = [ "<Control><Alt>KP_9" ];
      };

      "org/gnome/shell/extensions/unite" = {
        app-menu-ellipsize-mode = "end";
        app-menu-max-width = 0;
        enable-titlebar-actions = true;
        extend-left-box = false;
        greyscale-tray-icons = false;
        hide-activities-button = "auto";
        hide-app-menu-icon = false;
        hide-dropdown-arrows = true;
        hide-window-titlebars = "always";
        reduce-panel-spacing = false;
        restrict-to-primary-screen = true;
        show-desktop-name = true;
        show-legacy-tray = false;
        show-window-buttons = "always";
        show-window-title = "always";
      };

      # for virtualization
      # see https://nixos.wiki/wiki/Virt-manager
      "org/virt-manager/virt-manager/connections" = {
        autoconnect = [ "qemu:///system" ];
        uris = [ "qemu:///system" ];
      };

      "org/gnome/shell/extensions/hidetopbar" = {
        animation-time-autohide = 0.0;
        animation-time-overview = 0.0;
        hot-corner = true;
        mouse-sensitive = true;
        show-in-overview = true;
      };
    };
  };
}

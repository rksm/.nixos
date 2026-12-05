{ config, pkgs, ... }:

let
  lock-false = {
    Value = false;
    Status = "locked";
  };
  lock-true = {
    Value = true;
    Status = "locked";
  };
in
{
  programs = {
    firefox = {
      enable = true;
      # Unsandbox AutoConfig so autoConfig below can register window keybindings.
      package = pkgs.latest.firefox.override {
        extraAutoConfig = ''
          pref("general.config.sandbox_enabled", false);
        '';
      };
      languagePacks = [ "en-US" "de" ];

      # Bind Ctrl+Y to open a new tab at the end of the tab strip (ungrouped),
      # complementing native browser.tabs.insertAfterCurrent (Ctrl+T).
      autoConfig = ''
        try {
          Services.obs.addObserver((win) => {
            if (!win?.gBrowser || !win?.document) {
              return;
            }
            const doc = win.document;
            if (doc.getElementById("nixos-new-tab-at-end-keyset")) {
              return;
            }
            const keyset = doc.createXULElement("keyset");
            keyset.id = "nixos-new-tab-at-end-keyset";
            const key = doc.createXULElement("key");
            key.id = "nixos-new-tab-at-end-key";
            key.setAttribute("modifiers", "accel");
            key.setAttribute("key", "Y");
            key.addEventListener("command", () => {
              const tab = win.gBrowser.addTrustedTab(win.BROWSER_NEW_TAB_URL, {
                tabIndex: win.gBrowser.tabs.length,
              });
              win.gBrowser.selectedTab = tab;
              win.gURLBar.select();
            });
            keyset.appendChild(key);
            doc.documentElement.appendChild(keyset);
          }, "browser-delayed-startup-finished");
        } catch (e) {
          Cu.reportError(e);
        }
      '';

      /* ---- POLICIES ---- */
      # Check about:policies#documentation for options.
      policies = {
        DisableTelemetry = true;
        DisableFirefoxStudies = true;
        EnableTrackingProtection = {
          Value = true;
          Locked = false;
          Cryptomining = true;
          Fingerprinting = true;
        };
        DisablePocket = true;
        DisableFirefoxScreenshots = true;
        OverrideFirstRunPage = "";
        OverridePostUpdatePage = "";
        DontCheckDefaultBrowser = true;
        DisplayBookmarksToolbar = "always"; # alternatives: "never", "always" or "newtab"
        DisplayMenuBar = "default-off"; # alternatives: "always", "never" or "default-on", "default-off"
        SearchBar = "unified"; # alternative: "separate"

        /* ---- EXTENSIONS ---- */
        # Check about:support for extension/add-on ID strings.
        # Valid strings for installation_mode are "allowed", "blocked",
        # "force_installed" and "normal_installed".
        ExtensionSettings = {
          # "*".installation_mode = "blocked"; # blocks all addons except the ones specified below
          # uBlock Origin:
          "uBlock0@raymondhill.net" = {
            install_url = "https://addons.mozilla.org/firefox/downloads/latest/ublock-origin/latest.xpi";
            installation_mode = "force_installed";
          };
          # # Privacy Badger:
          # "jid1-MnnxcxisBPnSXQ@jetpack" = {
          #   install_url = "https://addons.mozilla.org/firefox/downloads/latest/privacy-badger17/latest.xpi";
          #   installation_mode = "force_installed";
          # };
          # 1Password:
          "{d634138d-c276-4fc8-924b-40a0ea21d284}" = {
            install_url = "https://addons.mozilla.org/firefox/downloads/latest/1password-x-password-manager/latest.xpi";
            installation_mode = "force_installed";
          };

          # dark reader
          "addon@darkreader.org" = {
            install_url = "https://addons.mozilla.org/firefox/downloads/latest/darkreader/latest.xpi";
            installation_mode = "force_installed";
          };

          # Toggle dark mode
          "toggle-dark-mode@Cimbali.github.com" = {
            install_url = "https://addons.mozilla.org/firefox/downloads/latest/toggle-dark-mode/latest.xpi";
            installation_mode = "force_installed";
          };

          # Multi-Account Containers
          "@testpilot-containers" = {
            install_url = "https://addons.mozilla.org/firefox/downloads/latest/multi-account-containers/latest.xpi";
            installation_mode = "force_installed";
          };

          # German spell checking dictionary
          "de-DE@dictionaries.addons.mozilla.org" = {
            install_url = "https://addons.mozilla.org/firefox/downloads/latest/dictionary-german/latest.xpi";
            installation_mode = "force_installed";
          };

          # firefox-cli, signed for the release that packages/firefox-cli pins.
          # Later updates come through the extension's own update URL.
          "ff-cli-bridge@respawn.pro" = {
            install_url = "https://github.com/respawn-llc/firefox-cli/releases/download/v${pkgs.firefox-cli.version}/firefox-cli-${pkgs.firefox-cli.version}.xpi";
            installation_mode = "force_installed";
          };
        };

        /* ---- PREFERENCES ---- */
        # Check about:config for options.
        Preferences = {
          "browser.contentblocking.category" = { Value = "strict"; Status = "locked"; };
          # Restore all windows, tabs and tab groups on every start. Restoring
          # later with Ctrl+Shift+T merges the tabs into the new window and
          # drops the tab groups.
          "browser.startup.page" = { Value = 3; Status = "locked"; };
          "extensions.pocket.enabled" = lock-false;
          "extensions.screenshots.disabled" = lock-true;
          "browser.topsites.contile.enabled" = lock-false;
          "browser.formfill.enable" = lock-false;
          "browser.search.suggest.enabled" = lock-false;
          "browser.search.suggest.enabled.private" = lock-false;
          "browser.urlbar.suggest.searches" = lock-false;
          "browser.urlbar.showSearchSuggestionsFirst" = lock-false;
          "browser.newtabpage.activity-stream.feeds.section.topstories" = lock-false;
          "browser.newtabpage.activity-stream.feeds.snippets" = lock-false;
          "browser.newtabpage.activity-stream.section.highlights.includePocket" = lock-false;
          "browser.newtabpage.activity-stream.section.highlights.includeBookmarks" = lock-false;
          "browser.newtabpage.activity-stream.section.highlights.includeDownloads" = lock-false;
          "browser.newtabpage.activity-stream.section.highlights.includeVisited" = lock-false;
          "browser.newtabpage.activity-stream.showSponsored" = lock-false;
          "browser.newtabpage.activity-stream.system.showSponsored" = lock-false;
          "browser.newtabpage.activity-stream.showSponsoredTopSites" = lock-false;
          "sidebar.revamp" = { Value = true; Status = "default"; };
          "sidebar.verticalTabs" = { Value = true; Status = "default"; };
          # Open new tabs natively after the current tab at creation time
          # (avoids vertical tab bar scrolling to the bottom when an extension
          # moves the tab after creation). Use Ctrl+Y (autoConfig above) to
          # open a new tab at the end of the tab strip.
          "browser.tabs.insertAfterCurrent" = { Value = true; Status = "default"; };
        };
      };
    };
  };
}

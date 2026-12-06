{
  config,
  lib,
  pkgs,
  ...
}:
{
  imports = [ ./telegram-mcp.nix ];
  home.packages = with pkgs; [
    agent-browser
    cf
    fastmail-cli
    firefox-cli
    # gog: Google Calendar and Gmail. The stable channel's version is far behind.
    latest.gogcli
    linear-cli
    omnisession
    ramp-cli
    slackcli
  ];
  # Firefox starts firefox-cli as its native messaging host.
  mozilla.firefoxNativeMessagingHosts = [ pkgs.firefox-cli ];
  # Skillshare needs real source directories. Codex needs real SKILL.md files.
  # These directories belong to their packages and refresh on activation.
  # A description replaces the package's own, which is often long; agents see
  # every skill's description in each session. A skill whose destination's
  # parent folder is missing, such as a project not synced to this machine, is
  # skipped.
  home.activation.copyPackagedSkills =
    let
      skillshare = "projects/ai/skillshare/skills";
      packagedSkills = [
        {
          src = "${pkgs.agent-browser}/skills/agent-browser";
          dest = "${skillshare}/agent-browser";
          description = "Drive a headless browser with the agent-browser CLI: open pages, click, fill forms, take screenshots, scrape data, and test web or Electron apps. Use for browser tasks; use firefox-cli when the task needs the user's own logged-in Firefox.";
        }
        {
          src = "${pkgs.cf}/share/cf/skills/cf-cli";
          dest = "${skillshare}/cf-cli";
          description = "Use Cloudflare's cf CLI for the Cloudflare API and Workers: sign-in, deploys, DNS, zones, D1, KV, and R2. Use for Cloudflare work in the terminal.";
        }
        {
          # Only the workspace project needs it.
          src = "${pkgs.fastmail-cli}/share/fm/skills/review-email";
          dest = "Documents/workspace/.agents/skills/review-email";
          description = "Triage the Fastmail inbox with the fm CLI in guided phases, with safety checks for personal mail and drafted replies. Use when the user asks to review, triage, or clean up their email.";
        }
        {
          src = "${pkgs.firefox-cli}/share/firefox-cli/skills/firefox-cli";
          dest = "${skillshare}/firefox-cli";
          description = "Control the user's own Firefox from the terminal: tabs, navigation, screenshots, DOM reads, and page actions in logged-in sessions. Use when a task needs the user's browser; not for web search.";
        }
        {
          src = "${pkgs.linear-cli}/share/linear-cli/skills/linear-cli";
          dest = "${skillshare}/linear-cli";
          description = null;
        }
        {
          src = "${pkgs.slackcli}/share/slackcli/skills/slackcli";
          dest = "${skillshare}/slackcli";
          description = null;
        }
      ];
      copySkill = skill: ''
        dest="${config.home.homeDirectory}/${skill.dest}"
        if [ -d "$(dirname "$dest")" ]; then
          run ${pkgs.rsync}/bin/rsync -rLpt --chmod=Du+w --delete "${skill.src}/" "$dest/"
          ${lib.optionalString (skill.description != null) ''
            run env D=${lib.escapeShellArg skill.description} \
              ${pkgs.yq-go}/bin/yq --front-matter=process -i '.description = strenv(D)' "$dest/SKILL.md"
          ''}
          run ${pkgs.gnused}/bin/sed -i '1a\
        # Managed by shared/home/agent-tools.nix, which may also set its description.\
        # Do not edit this copy. Home Manager overwrites it on activation.\
        # Change the package definition under packages/ instead.' "$dest/SKILL.md"
        else
          echo "Skipping $dest: its parent folder is missing"
        fi
      '';
    in
    lib.hm.dag.entryAfter [ "linkGeneration" ] (lib.concatMapStrings copySkill packagedSkills);

}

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
  home.activation.copyPackagedSkills = lib.hm.dag.entryAfter [ "linkGeneration" ] ''
    skills_dir="${config.home.homeDirectory}/projects/ai/skillshare/skills"
    run mkdir -p "$skills_dir/fastmail"
    run ${pkgs.rsync}/bin/rsync -rLpt --chmod=Du+w --delete \
      "${pkgs.agent-browser}/skills/agent-browser/" "$skills_dir/agent-browser/"
    run ${pkgs.rsync}/bin/rsync -rLpt --chmod=Du+w --delete \
      "${pkgs.cf}/share/cf/skills/cf-cli/" "$skills_dir/cf-cli/"
    run ${pkgs.rsync}/bin/rsync -rLpt --chmod=Du+w --delete \
      "${pkgs.fastmail-cli}/share/fm/skills/review-email/" "$skills_dir/fastmail/review-email/"
    run ${pkgs.rsync}/bin/rsync -rLpt --chmod=Du+w --delete \
      "${pkgs.firefox-cli}/share/firefox-cli/skills/firefox-cli/" "$skills_dir/firefox-cli/"
    run ${pkgs.rsync}/bin/rsync -rLpt --chmod=Du+w --delete \
      "${pkgs.linear-cli}/share/linear-cli/skills/linear-cli/" "$skills_dir/linear-cli/"
    run ${pkgs.rsync}/bin/rsync -rLpt --chmod=Du+w --delete \
      "${pkgs.slackcli}/share/slackcli/skills/slackcli/" "$skills_dir/slackcli/"
    run ${pkgs.gnused}/bin/sed -i '1a\
    # Managed by shared/home/agent-tools.nix.\
    # Do not edit this copy. Home Manager overwrites it on activation.\
    # Change the package definition under packages/ instead.' \
      "$skills_dir/agent-browser/SKILL.md" \
      "$skills_dir/cf-cli/SKILL.md" \
      "$skills_dir/fastmail/review-email/SKILL.md" \
      "$skills_dir/firefox-cli/SKILL.md" \
      "$skills_dir/linear-cli/SKILL.md" \
      "$skills_dir/slackcli/SKILL.md"
  '';

}

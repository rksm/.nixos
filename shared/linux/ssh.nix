{ config, pkgs, lib, ... }:
{
  options = {
    ssh-password-auth.enable = lib.mkEnableOption "ssh-password-auth";
  };

  config = {
    programs.gnupg.agent.enableSSHSupport = false;

    services.openssh = {
      enable = true;
      settings = {
        X11Forwarding = true;
        PermitRootLogin = "no";
        PasswordAuthentication = config.ssh-password-auth.enable;
        # all-my-agents shares one SSH connection per machine for all its
        # commands, transcript reads, and streams; the default of 10 sessions
        # refused new commands from airy's dashboard.
        MaxSessions = 64;
      };
      # openFirewall = true;
    };
  };
}

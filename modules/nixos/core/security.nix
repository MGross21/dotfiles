{ config, ... }:
{
  services.gnome.gnome-keyring.enable = true;

  system.checks = [ config.environment.etc.sudoers.source ];

  security.sudo-rs = {
    enable = true;
    extraConfig = ''
      Defaults pwfeedback
    '';
  };

  environment.sessionVariables.SUDO_PROMPT = "%u password: ";
}

{ ... }:
{
  services.gnome.gnome-keyring.enable = true;

  security.sudo-rs = {
    enable = true;
    extraConfig = ''
      Defaults pwfeedback
    '';
  };

  environment.sessionVariables.SUDO_PROMPT = "%u password: ";
}

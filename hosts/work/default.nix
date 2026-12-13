{ lib, ... }:
{
  theming.name = "osaka-jade";

  dev = {
    jvm.enable = false;
    android.enable = false;
    apple.enable = true;
  };

  homebrew = {
    onActivation.cleanup = lib.mkForce "none";
    brews = [
      "marksman"
      "swift-format"
      "xcodegen"
    ];
    casks = [ "claude-code" ];
  };

  home-manager.sharedModules = [
    {
      programs.nix-index.enable = lib.mkForce false;
      programs.nix-index-database.comma.enable = lib.mkForce false;
      manual.manpages.enable = false;
    }
  ];
}

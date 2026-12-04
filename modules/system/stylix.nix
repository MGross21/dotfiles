{ config, lib, ... }:
let
  data = (import ../../themes).${config.theming.name};
in
{
  stylix = {
    enable = true;
    base16Scheme = data.yaml;
    image = lib.mkDefault data.wallpaper;
    polarity = "dark";
    fonts = { inherit (config.theming.fonts) sansSerif monospace serif; };
    homeManagerIntegration.autoImport = false;
    # TODO: drop once stylix bumps its release to match nixpkgs (27.05)
    enableReleaseChecks = false;
  };
}

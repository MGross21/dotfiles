{
  mactahoe-gtk,
  mactahoe-icons,
  nixpkgs-ladybird,
}:
final: prev: {
  cosmic-theme-gen = final.callPackage ./cosmic-theme-gen { };

  kimun = final.callPackage ./kimun { };

  inherit (nixpkgs-ladybird.legacyPackages.${final.stdenv.hostPlatform.system}) ladybird;

  palette-cursors = final.callPackage ./palette-cursors { };

  msi-perkeyrgb = final.callPackage ./msi-perkeyrgb { };

  xtool = final.callPackage ./xtool { };

  t3code = prev.t3code.override {
    enableCodex = false;
    t3code-unwrapped = final.callPackage ./t3code { inherit (prev.t3code) unwrapped; };
  };

  mactahoe-gtk-theme = final.callPackage ./mactahoe/gtk.nix { src = mactahoe-gtk; };
  mactahoe-icon-theme = final.callPackage ./mactahoe/icons.nix { src = mactahoe-icons; };
  mactahoe-cursor-theme = final.callPackage ./mactahoe/cursors.nix { src = mactahoe-icons; };
}

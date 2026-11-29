{
  mactahoe-gtk,
  mactahoe-icons,
  omarchy,
}:
final: prev: {
  cosmic-theme-gen = final.callPackage ./cosmic-theme-gen { };

  kimun = final.callPackage ./kimun { };

  msi-perkeyrgb = final.callPackage ./msi-perkeyrgb { };

  xtool = final.callPackage ./xtool { };

  t3code = prev.t3code.override { enableCodex = false; };

  omarchy-shell = final.callPackage ./omarchy-shell { src = omarchy; };

  mactahoe-gtk-theme = final.callPackage ./mactahoe/gtk.nix { src = mactahoe-gtk; };
  mactahoe-icon-theme = final.callPackage ./mactahoe/icons.nix { src = mactahoe-icons; };
  mactahoe-cursor-theme = final.callPackage ./mactahoe/cursors.nix { src = mactahoe-icons; };
}

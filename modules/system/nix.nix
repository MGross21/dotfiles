{ inputs, ... }:
{
  nix.settings = {
    experimental-features = [
      "nix-command"
      "flakes"
    ];
    accept-flake-config = true;
    warn-dirty = false;
    keep-outputs = true;
    builders-use-substitutes = true;
    connect-timeout = 5;
    fallback = true;
  };

  nixpkgs = {
    config.allowUnfree = true;
    overlays = [ inputs.self.overlays.default ];
  };
}

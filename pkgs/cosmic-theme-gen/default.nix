{ lib, rustPlatform }:
rustPlatform.buildRustPackage {
  pname = "cosmic-theme-gen";
  version = "0.1.0";

  src = lib.fileset.toSource {
    root = ./.;
    fileset = lib.fileset.unions [
      ./Cargo.toml
      ./Cargo.lock
      ./src
    ];
  };

  cargoHash = "sha256-/b/nLGFeArdf9HphQlegBY59FdVxrfg1qVBeD1NPTz8=";

  meta = {
    description = "Render a COSMIC theme from base colors into cosmic-config files";
    mainProgram = "cosmic-theme-gen";
    platforms = lib.platforms.linux;
  };
}

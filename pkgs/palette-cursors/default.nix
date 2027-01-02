{
  lib,
  stdenvNoCC,
  fetchFromGitHub,
  clickgen,
  librsvg,
  python3,
  themeName ? "palette",
  base ? "#000000",
  outline ? "#ffffff",
}:
stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "palette-cursors";
  version = "2.0.1";

  src = fetchFromGitHub {
    owner = "ful1e5";
    repo = "apple_cursor";
    tag = "v${finalAttrs.version}";
    hash = "sha256-gWdumtTFeTOu//APtaf255v9Hx61H1KtCfWZ39wPkFo=";
  };

  nativeBuildInputs = [
    clickgen
    librsvg
    python3
  ];

  buildPhase = ''
    runHook preBuild
    python3 ${./recolor.py} svg ${
      lib.escapeShellArgs [
        base
        outline
      ]
    }
    mkdir bitmaps
    find svg -name '*.svg' -print0 | xargs -0 -P "$NIX_BUILD_CORES" -I{} sh -c \
      'rsvg-convert -w 256 -h 256 -o "bitmaps/$(basename "$1" .svg).png" "$1"' _ {}
    ctgen configs/x.build.toml -p x11 -s 24 32 48 64 -d bitmaps -o "$PWD/themes" \
      -n ${lib.escapeShellArg themeName} -c "Palette cursors"
    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall
    mkdir -p $out/share/icons
    cp -r themes/* $out/share/icons/
    test -e $out/share/icons/${lib.escapeShellArg themeName}/cursors/left_ptr
    runHook postInstall
  '';

  meta = {
    description = "apple_cursor recolored from a two-color palette";
    homepage = "https://github.com/ful1e5/apple_cursor";
    license = lib.licenses.gpl3Only;
    platforms = lib.platforms.linux;
  };
})

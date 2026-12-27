{
  lib,
  stdenvNoCC,
  androidenv,
  fetchFromGitHub,
  formats,
  geist-font,
  imagemagick,
  jdk_headless,
  kotlin,
  librsvg,
  python3Packages,
  zip,
  themes,
  settings,
}:
let
  platform = "34";
  buildTools = "36.0.0";
  sdk =
    ((androidenv.override { licenseAccepted = true; }).composeAndroidPackages {
      platformVersions = [ platform ];
      buildToolsVersions = [ buildTools ];
      includeEmulator = false;
      includeSystemImages = false;
      includeNDK = false;
      includeCmake = false;
    }).androidsdk;
  root = "${sdk}/libexec/android-sdk";

  arcticons = fetchFromGitHub {
    owner = "Arcticons-Team";
    repo = "Arcticons";
    tag = "16.0.0";
    rootDir = "icons/white";
    hash = "sha256-vMnkfvEcyJLm+g4+Qivv2/E6KTZTgUOfdpuxdrMcvX4=";
  };
  icons = lib.unique ([ "apps" ] ++ lib.attrValues settings.icons);

  config = (formats.json { }).generate "config.json" (
    settings
    // {
      themes = lib.mapAttrsToList (
        name:
        { colors, accent, ... }:
        {
          inherit name accent;
          inherit (colors) bg fg;
          bright = colors.brightWhite;
          swatches = [
            colors.red
            colors.green
            colors.brightYellow
            colors.magenta
            accent
          ];
        }
      ) themes;
    }
  );
in
stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "tv-home";
  version = "1";

  src = lib.fileset.toSource {
    root = ./.;
    fileset = lib.fileset.unions [
      ./AndroidManifest.xml
      ./res
      ./src
    ];
  };

  nativeBuildInputs = [
    imagemagick
    jdk_headless
    kotlin
    librsvg
    python3Packages.fonttools
    zip
  ];

  env = {
    ANDROID_JAR = "${root}/platforms/android-${platform}/android.jar";
    SANS = "${geist-font}/share/fonts/truetype/Geist[wght].ttf";
  };

  buildPhase = ''
    runHook preBuild
    export PATH=$PATH:${root}/build-tools/${buildTools}

    mkdir assets
    cp ${config} assets/config.json
    pyftsubset "$SANS" --unicodes=U+20-7E,U+A0-17F,U+2010-2026 --output-file=assets/sans.ttf
    for icon in ${toString icons}; do
      rsvg-convert -w 128 -h 128 --stylesheet <(echo '* { stroke-width: 2px !important }') ${arcticons}/$icon.svg -o assets/icon-$icon.png
    done
    ${lib.concatStrings (
      lib.mapAttrsToList (name: t: ''
        magick ${t.wallpaper} -resize 1920x1080^ -gravity center -extent 1920x1080 -strip full.png
        magick full.png -evaluate multiply 0.65 -quality 90 assets/${name}-wall.jpg
        magick full.png -resize 25% -blur 0x9 -modulate 95,115 assets/${name}-blur.png
      '') themes
    )}

    aapt2 compile --dir res -o res.zip
    aapt2 link res.zip -I "$ANDROID_JAR" --manifest AndroidManifest.xml -A assets \
      --min-sdk-version ${platform} --target-sdk-version ${platform} --proguard rules.pro -o app.apk
    kotlinc src -Werror -jvm-target 17 -no-reflect -cp "$ANDROID_JAR" -include-runtime -d classes.jar
    java -cp ${root}/build-tools/${buildTools}/lib/d8.jar com.android.tools.r8.R8 \
      --release --min-api ${platform} --lib "$ANDROID_JAR" --lib ${kotlin}/lib/annotations-13.0.jar --pg-conf rules.pro --output . classes.jar
    touch -d @315532800 classes.dex
    zip -qX app.apk classes.dex
    zipalign 4 app.apk aligned.apk
    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall
    install -Dm644 aligned.apk $out/${finalAttrs.pname}.apk
    runHook postInstall
  '';

  passthru.appId = "dev.dotfiles.tvhome";

  meta = {
    description = "Tiling-style Android TV home screen themed from the dotfiles palettes";
    platforms = [ "x86_64-linux" ];
  };
})

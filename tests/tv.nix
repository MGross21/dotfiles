{
  lib,
  runCommand,
  androidenv,
  android-tools,
  apksigner,
  imagemagick,
  jdk_headless,
  mkTv,
  tv,
}:
let
  platform = "34";
  abi = "x86";
  image = "android-tv";
  sdk =
    ((androidenv.override { licenseAccepted = true; }).composeAndroidPackages {
      platformVersions = [ platform ];
      includeEmulator = true;
      includeSystemImages = true;
      systemImageTypes = [ image ];
      abiVersions = [ abi ];
      includeNDK = false;
      includeCmake = false;
    }).androidsdk;

  app = mkTv (
    tv
    // {
      product = "sdk_google_atv_x86";
      stockHome = [ "com.google.android.tvlauncher" ];
      launcher = tv.launcher // {
        keys."142" = "tv.twitch.android.app"; # F12
        sampleInputs = [
          "HDMI 1"
          "HDMI 2"
          "HDMI 3"
          "HDMI 4"
          "Antenna"
        ];
      };
    }
  );

  stubs = {
    "com.amazon.amazonvideo.livingroom" = "Prime Video";
    "com.disney.disneyplus" = "Disney+";
    "com.example.unlisted" = "Unlisted";
    "com.hulu.livingroomplus" = "Hulu";
    "com.instagram.airwave" = "Instagram";
    "com.netflix.ninja" = "Netflix";
    "com.peacocktv.peacockandroid" = "Peacock";
    "com.spotify.tv.android" = "Spotify";
    "com.tubitv" = "Tubi";
    "tv.twitch.android.app" = "Twitch";
  };
in
runCommand "tv-test"
  {
    requiredSystemFeatures = [ "kvm" ];
    nativeBuildInputs = [
      android-tools
      apksigner
      app
      imagemagick
      jdk_headless
    ];
    ANDROID_HOME = "${sdk}/libexec/android-sdk";
    IMAGE = "system-images/android-${platform}/${image}/${abi}/";
    PLATFORM = platform;
    ABI = abi;
    LAUNCHER = app.launcher.appId;
    STUBS = lib.concatLines (lib.mapAttrsToList (id: label: "${id} ${label}") stubs);
    THEMES = lib.attrNames (import ../themes);
  }
  ''
    source ${./tv.sh}
  ''

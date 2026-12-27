{ lib, ... }:
{
  perSystem =
    { pkgs, system, ... }:
    let
      mkTv =
        config:
        let
          launcher = pkgs.callPackage ../pkgs/tv-home {
            themes = import ../themes;
            settings = config.launcher;
          };
        in
        pkgs.writeShellApplication {
          name = "tv";
          inheritPath = false;
          runtimeInputs = with pkgs; [
            android-tools
            apksigner
            coreutils
            findutils
            gnugrep
            gnused
            jdk_headless
          ];
          runtimeEnv = {
            PRODUCT = config.product;
            TAKE_HOME = lib.boolToString config.takeHome;
            CLOCK_SCREENSAVER = lib.boolToString config.clockScreensaver;
            ALLOW = lib.concatLines (config.launcher.apps.home ++ config.launcher.apps.more);
            DISABLE = lib.concatLines config.disabled;
            STOCK_HOME = lib.concatLines config.stockHome;
            LAUNCHER = launcher.appId;
            APK = "${launcher}/${launcher.pname}.apk";
          };
          text = builtins.readFile ../scripts/tv.sh;
          passthru = { inherit launcher; };
        };

      tv = import ../tv;
      test = pkgs.callPackage ../tests/tv.nix { inherit mkTv tv; };
    in
    lib.mkIf (system == "x86_64-linux") {
      packages.tv-home = (mkTv tv).launcher;
      legacyPackages.tvTest = test;

      apps.tv = {
        type = "app";
        program = lib.getExe (mkTv tv);
        meta.description = "Apply, check or restore the TV declared in tv/default.nix";
      };

      apps.tv-previews = {
        type = "app";
        program = lib.getExe (
          pkgs.writeShellApplication {
            name = "tv-previews";
            inheritPath = false;
            runtimeInputs = [ pkgs.coreutils ];
            text = ''
              [ -f flake.nix ] || { echo "run from the repo root" >&2; exit 1; }
              install -Dm644 -t Pictures/screenshots/tv ${test}/*.jpg
            '';
          }
        );
        meta.description = "Render the TV README screenshots into Pictures/screenshots/tv";
      };
    };
}

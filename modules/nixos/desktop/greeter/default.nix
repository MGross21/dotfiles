{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.desktop;
  c = config.theming.colors;
  data = (import ../../../../themes).${config.theming.name};
  ly = color: "0x00${lib.removePrefix "#" color}";

  sessions = pkgs.runCommand "greeter-sessions" { } ''
    mkdir -p $out/share/wayland-sessions
    sed -e 's/^Name=.*/Name=Hyprland/' \
      -e 's|^Exec=|Exec=${lib.getExe' pkgs.coreutils "env"} UWSM_SILENT_START=1 |' \
      ${config.services.displayManager.sessionData.desktops}/share/wayland-sessions/hyprland-uwsm.desktop \
      > $out/share/wayland-sessions/hyprland-uwsm.desktop
  '';

  lyPackage = pkgs.ly.overrideAttrs (old: {
    patches = (old.patches or [ ]) ++ [ ./ly-battery-thread.patch ];
  });

  cosmic-greeter = pkgs.cosmic-greeter.overrideAttrs (old: {
    patches = (old.patches or [ ]) ++ [ ./cosmic-greeter-hide-keyboard.patch ];
  });
in
{
  options.desktop.greeter = lib.mkOption {
    type = lib.types.enum [
      "ly"
      "cosmic"
    ];
    default = "ly";
    description = "Login screen of the Hyprland desktop.";
  };

  config = lib.mkIf (cfg.enable && cfg.environment == "hyprland") (
    lib.mkMerge [
      (lib.mkIf (cfg.greeter == "ly") {
        services.displayManager.ly = {
          enable = true;
          package = lyPackage;
          x11Support = false;
          settings = {
            waylandsessions = "${sessions}/share/wayland-sessions";

            animation = "colormix";
            bigclock = "en";
            bigclock_12hr = true;
            clear_password = true;
            text_in_center = true;

            bg = ly c.bg;
            fg = ly c.fg;
            border_fg = ly config.theming.accent;
            error_bg = ly c.bg;
            error_fg = "0x01${lib.removePrefix "#" c.red}"; # 0x01 is bold
            cmatrix_fg = ly c.green;
            # The VT snaps these to palette slots: gray up to 0x55 is bright black, channels below 0x80 are black as background.
            colormix_col1 = ly c.black;
            colormix_col2 = ly data.lyAccent;
            colormix_col3 = ly c.black;
            doom_top_color = ly c.red;
            doom_middle_color = ly c.yellow;
            doom_bottom_color = ly c.blue;
            gameoflife_fg = ly c.green;
          };
        };
      })

      (lib.mkIf (cfg.greeter == "cosmic") {
        security.pam.services.greetd.enableGnomeKeyring = true;

        services.displayManager.cosmic-greeter = {
          enable = true;
          package = pkgs.symlinkJoin {
            name = "cosmic-greeter-wrapped";
            paths = [ cosmic-greeter ];
            nativeBuildInputs = [ pkgs.makeWrapper ];
            postBuild = ''
              wrapProgram $out/bin/cosmic-greeter-start \
                --set X11_EXTRA_RULES_XML ${pkgs.xkeyboard_config}/share/X11/xkb/rules/base.extras.xml \
                --set XCURSOR_THEME ${config.stylix.cursor.name} \
                --set XCURSOR_SIZE ${toString config.stylix.cursor.size} \
                --set XCURSOR_PATH ${config.stylix.cursor.package}/share/icons
              wrapProgram $out/bin/cosmic-greeter \
                --set XDG_DATA_DIRS ${sessions}/share:${cfg.cosmicTheme}/share
            '';
            inherit (cosmic-greeter) meta;
          };
        };
      })
    ]
  );
}

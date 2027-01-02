{
  config,
  lib,
  pkgs,
  inputs,
  ...
}:
let
  data = (import ../../../themes).${config.theming.name};
  gtkTheme = "adw-gtk3-dark";
  iconTheme = "Kora-Papirus";
  cursorTheme = "palette-${config.theming.name}";
  # Both hooks spawn processes for each of the ~50k symlinks.
  papirus = (pkgs.papirus-icon-theme.override { color = data.folders; }).overrideAttrs {
    dontCheckForBrokenSymlinks = true;
    dontRewriteSymlinks = true;
  };
  # GTK tries every fallback name in one theme before its parents, so Papirus fills kora's gaps here.
  koraPapirus = pkgs.runCommand "kora-papirus-icon-theme" { } ''
    theme=$out/share/icons/${iconTheme}
    mkdir -p $theme/mimetypes
    cp -r --no-preserve=mode ${pkgs.kora-icon-theme}/share/icons/kora/mimetypes/scalable $theme/mimetypes/
    rm $theme/mimetypes/scalable/inode-directory.svg
    cp -rL --no-preserve=mode --update=none \
      ${papirus}/share/icons/Papirus/64x64/mimetypes/. $theme/mimetypes/scalable/
    ln -s ${indexTheme} $theme/index.theme
  '';
  indexTheme = (pkgs.formats.ini { }).generate "index.theme" {
    "Icon Theme" = {
      Name = iconTheme;
      Comment = "Kora file types over Papirus";
      Inherits = "Papirus-Dark,hicolor";
      Directories = "mimetypes/scalable";
    };
    "mimetypes/scalable" = {
      Context = "MimeTypes";
      Size = 64;
      MinSize = 8;
      MaxSize = 512;
      Type = "Scalable";
    };
  };
  c = config.theming.colors;
  rm = lib.removePrefix "#";

  cosmicTheme =
    pkgs.runCommand "cosmic-theme-${config.theming.name}"
      { nativeBuildInputs = [ pkgs.cosmic-theme-gen ]; }
      ''
        XDG_CONFIG_HOME=$out/share cosmic-theme-gen ${
          lib.escapeShellArgs [
            c.bg
            c.fg
            config.theming.accent
            c.green
            c.yellow
            c.red
          ]
        }
      '';
  cosmicOutputs = lib.unique (
    lib.optional (config.desktop.primaryMonitor != "") config.desktop.primaryMonitor
    ++ [
      "eDP-1"
      "HDMI-A-1"
      "DP-1"
      "DP-2"
    ]
  );

  qtFont = font: ''"${font.name},${toString config.stylix.fonts.sizes.applications}"'';
  gtkCss = config.lib.stylix.colors {
    template = builtins.readFile "${inputs.stylix}/modules/gtk/gtk.css.mustache";
    extension = ".css";
  };

  qtctColors =
    let
      b = config.lib.stylix.colors;
      # QPalette::ColorRole order.
      roles =
        text:
        lib.concatMapStringsSep ", " (hex: "#ff${hex}") [
          text
          b.base01
          b.base03
          b.base02
          b.base00
          b.base02
          text
          b.base07
          text
          b.base01
          b.base00
          "000000"
          (rm config.theming.accent)
          b.base00
          b.base0D
          b.base0E
          b.base02
          b.base00
          b.base01
          b.base05
          b.base04
        ];
    in
    pkgs.writeText "stylix.conf" (
      lib.generators.toINI { } {
        ColorScheme = {
          active_colors = roles b.base05;
          inactive_colors = roles b.base05;
          disabled_colors = roles b.base03;
        };
      }
    );

  qtctConf = lib.generators.toINI { } {
    Appearance = {
      custom_palette = true;
      color_scheme_path = "${qtctColors}";
      icon_theme = iconTheme;
      standard_dialogs = "default";
      style = "Fusion";
    };
    Fonts = {
      general = qtFont config.stylix.fonts.sansSerif;
      fixed = qtFont config.stylix.fonts.monospace;
    };
  };
in
{
  options.desktop.cosmicTheme = lib.mkOption {
    type = lib.types.package;
    readOnly = true;
    default = cosmicTheme;
    description = "COSMIC theme config tree rendered from the palette.";
  };

  config = {
    environment.systemPackages = [ papirus ] ++ lib.optional config.desktop.enable koraPapirus;

    environment.sessionVariables = {
      XCURSOR_THEME = config.stylix.cursor.name;
      XCURSOR_SIZE = toString config.stylix.cursor.size;
    };

    home-manager.sharedModules = [
      (lib.mkIf config.services.displayManager.cosmic-greeter.enable {
        xdg.configFile."cosmic" = {
          source = "${cosmicTheme}/share/cosmic";
          recursive = true;
        };
        xdg.stateFile."cosmic/com.system76.CosmicBackground/v1/wallpapers".text = "[${
          lib.concatMapStrings (o: ''("${o}", Path("${toString data.wallpaper}")),'') cosmicOutputs
        }]";
      })
      {
        home.pointerCursor = {
          enable = true;
          inherit (config.stylix.cursor) package name size;
        };
        services.xsettingsd = {
          enable = config.desktop.enable && config.desktop.environment == "hyprland";
          settings = {
            "Net/ThemeName" = gtkTheme;
            "Net/IconThemeName" = iconTheme;
            "Gtk/CursorThemeName" = config.stylix.cursor.name;
            "Gtk/CursorThemeSize" = config.stylix.cursor.size;
            "Net/SoundThemeName" = "freedesktop";
            "Net/EnableEventSounds" = true;
            "Net/EnableInputFeedbackSounds" = false;
            "Xft/Antialias" = true;
            "Xft/Hinting" = true;
            "Xft/HintStyle" = "hintslight";
            "Xft/RGBA" = "none";
          };
        };
        systemd.user.services.xsettingsd.Unit.ConditionEnvironment = "DISPLAY";
        home.pointerCursor.gtk.enable = config.desktop.enable;
        gtk = lib.mkIf config.desktop.enable {
          enable = true;
          theme = {
            name = gtkTheme;
            package = pkgs.adw-gtk3;
          };
          iconTheme.name = iconTheme;
          font = {
            inherit (config.stylix.fonts.sansSerif) name;
            size = config.stylix.fonts.sizes.applications;
          };
          gtk3.extraConfig.gtk-application-prefer-dark-theme = true;
          gtk4 = {
            theme = null; # libadwaita takes the palette from gtk.css
            extraConfig.gtk-application-prefer-dark-theme = true;
          };
        };
        dconf.settings."org/gnome/desktop/interface" = {
          cursor-theme = config.stylix.cursor.name;
          cursor-size = config.stylix.cursor.size;
          color-scheme = "prefer-dark";
        };
        xdg.configFile = {
          "qt5ct/qt5ct.conf".text = qtctConf;
          "qt6ct/qt6ct.conf".text = qtctConf;
        }
        // lib.optionalAttrs config.desktop.enable {
          "gtk-3.0/gtk.css".source = gtkCss;
          "gtk-4.0/gtk.css".source = gtkCss;
        };
      }
    ];

    stylix = {
      fonts.sizes.applications = 11;
      cursor = lib.mkDefault {
        package = pkgs.palette-cursors.override {
          themeName = cursorTheme;
          base = c.bg;
          outline = c.brightWhite;
        };
        name = cursorTheme;
        size = 24;
      };
      targets = {
        console.enable = true;
        regreet.enable = false; # unused DM; silences a rename warning
      };
    };

    environment.etc."hypr/colors.lua".text =
      "return "
      + lib.generators.toLua { } {
        active_border = "rgba(${rm config.theming.accent}ff)";
        background = "rgb(${rm c.bg})";
        inactive_border = "rgba(00000000)";
        shadow = "rgba(${rm c.black}b3)";
        glass_tint = lib.fromHexString "${rm c.bg}a0";
      };

    environment.etc."hypr/hyprpaper.conf".text = ''
      preload = ${toString data.wallpaper}

      wallpaper {
          monitor =
          path = ${toString data.wallpaper}
      }

      ipc = true
      splash = false
    '';

    environment.etc."hypr/hyprlock.conf".text =
      let
        rgba = hex: alpha: "rgba(${rm hex}${alpha})";
        sans = config.stylix.fonts.sansSerif.name;
        mono = config.stylix.fonts.monospace.name;
        margin = 96;
        at = x: y: "${toString x}, ${toString y}";
        host = lib.toUpper config.networking.hostName;
        fingerprint = config.services.fprintd.enable;
        caps = text: "<span font_family='${mono}' letter_spacing='3072'>${text}</span>";
        # Empty command output renders as "Sample Text".
        script =
          name: text:
          lib.getExe (
            pkgs.writeShellApplication {
              name = "hyprlock-${name}";
              inheritPath = false;
              runtimeInputs = with pkgs; [
                coreutils
                gnused
                playerctl
              ];
              inherit text;
            }
          );
        clock = script "clock" ''
          echo "$(date +%-I:%M)<span font_family='${mono}' size='12%' letter_spacing='3072'> $(date +%p)</span>"
        '';
        dateline = script "date" ''
          echo "${caps "$(date '+%A  ·  %d %B' | tr '[:lower:]' '[:upper:]')"}"
        '';
        media = script "media" ''
          case "$(playerctl status 2>/dev/null)" in
            Playing) alpha=100% ;;
            Paused) alpha=50% ;;
            *) echo " "; exit 0 ;;
          esac
          esc() { sed 's/&/\&amp;/g; s/</\&lt;/g; s/>/\&gt;/g'; }
          title=$(playerctl metadata title 2>/dev/null | esc || true)
          artist=$(playerctl metadata artist 2>/dev/null | esc || true)
          echo "<span alpha=\"$alpha\">$title<span foreground=\"#${rm c.brightBlack}\">  ·  $artist</span></span>"
        '';
        status = script "status" ''
          parts="${host}"
          for bat in /sys/class/power_supply/BAT*; do
            [ -r "$bat/capacity" ] || continue
            read -r pct <"$bat/capacity"
            read -r state <"$bat/status"
            case "$state" in
              Charging) parts="$parts  ·  CHARGING $pct%" ;;
              *) parts="$parts  ·  BATTERY $pct%" ;;
            esac
            break
          done
          echo "${caps "$parts"}"
        '';
        monitor = config.desktop.primaryMonitor;
        bottomLeft = {
          inherit monitor;
          halign = "left";
          valign = "bottom";
        };
        bottomRight = {
          inherit monitor;
          halign = "right";
          valign = "bottom";
          text_align = "right";
        };
        input = {
          height = 52;
          gap = 28;
        };
        dateY = margin + input.height + input.gap;
      in
      inputs.home-manager.lib.hm.generators.toHyprconf {
        importantPrefixes = [
          "$"
          "bezier"
        ];
        attrs = {
          general = {
            hide_cursor = true;
            ignore_empty_input = true;
            fail_timeout = 2500;
          };

          animations = {
            enabled = true;
            bezier = "easeOut, 0.16, 1, 0.3, 1";
            animation = [
              "fadeIn, 1, 5, easeOut"
              "fadeOut, 1, 4, easeOut"
              "inputFieldColors, 1, 3, easeOut"
              "inputFieldDots, 1, 2, easeOut"
            ];
          };

          background = {
            monitor = "";
            path = toString data.wallpaper;
            blur_passes = 2;
            blur_size = 8;
            brightness = 0.6;
            contrast = 0.95;
            vibrancy = 0.2;
            noise = 0.015;
          };

          label = [
            (
              bottomLeft
              // {
                text = "cmd[update:60000] ${dateline}";
                font_family = mono;
                font_size = 12;
                color = rgba config.theming.accent "e6";
                position = at margin dateY;
              }
            )
            (
              bottomLeft
              // {
                text = "cmd[update:1000] ${clock}";
                font_family = "${sans} Thin";
                font_size = 168;
                color = rgba c.white "f2";
                position = at (margin - 12) (dateY + 24);
              }
            )
            (
              bottomRight
              // {
                text = "cmd[update:5000] ${media}";
                font_family = sans;
                font_size = 14;
                color = rgba c.white "e6";
                position = at (-margin) (margin + 36);
              }
            )
            (
              bottomRight
              // {
                text = "cmd[update:30000] ${status}";
                font_family = mono;
                font_size = 11;
                color = rgba c.white "80";
                position = at (-margin) margin;
              }
            )
          ]
          ++ lib.optional fingerprint (
            bottomLeft
            // {
              text = "$FPRINTPROMPT";
              font_family = sans;
              font_size = 11;
              color = rgba c.white "80";
              position = at margin (margin - 32);
            }
          );

          input-field = bottomLeft // {
            size = at 380 input.height;
            position = at margin margin;
            rounding = 14;
            outline_thickness = 1;
            dots_center = false;
            dots_size = 0.22;
            dots_spacing = 0.5;
            fade_on_empty = false;
            font_family = sans;
            placeholder_text = ''<span foreground="##${rm c.brightBlack}">${caps "PASSWORD"}</span>'';
            fail_text = "$FAIL  ·  $ATTEMPTS";
            inner_color = rgba c.white "0f";
            outer_color = rgba c.white "26";
            font_color = rgba c.white "f2";
            check_color = rgba config.theming.accent "cc";
            fail_color = rgba data.qs.urgent "e6";
            capslock_color = rgba data.qs.warn "cc";
          };
        }
        // lib.optionalAttrs fingerprint {
          auth."fingerprint:enabled" = true;
        };
      };
  };
}

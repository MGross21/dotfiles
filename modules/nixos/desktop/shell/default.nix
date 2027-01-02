{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.desktop.shell;
  c = config.theming.colors;
  data = (import ../../../../themes).${config.theming.name};
  rm = lib.removePrefix "#";

  baseTheme = (pkgs.formats.json { }).generate "shell-theme-base.json" {
    colors = {
      inherit (c) bg fg red;
      inherit (config.theming) accent;
      muted = c.brightBlack;
      inherit (data.qs) good warn urgent;
    };
    fonts = {
      sans = config.theming.fonts.sansSerif.name;
      mono = config.theming.fonts.monospace.name;
    };
    bar = {
      inherit (cfg.bar)
        height
        gap
        margin
        fill
        ;
    };
    inherit panelRadius;
    labelLight = c.brightWhite;
    labelDark = c.bg;
    icons = "${iconFont}";
  };

  # FILL stays variable; the other axes are pinned.
  iconFont =
    pkgs.runCommand "shell-icons.ttf"
      { nativeBuildInputs = [ (pkgs.python3.withPackages (p: [ p.fonttools ])) ]; }
      ''
        pyftsubset "${pkgs.material-symbols}/share/fonts/truetype/MaterialSymbolsRounded[FILL,GRAD,opsz,wght].ttf" \
          --glyphs=${lib.concatStringsSep "," (lib.splitString "\n" (lib.fileContents ./icons.txt))} \
          --text=abcdefghijklmnopqrstuvwxyz0123456789_ \
          --no-layout-closure --layout-features='*' --output-file=subset.ttf
        fonttools varLib.instancer -q subset.ttf opsz=20 GRAD=0 wght=500 -o $out
      '';

  theme =
    pkgs.runCommand "shell-theme.json"
      {
        nativeBuildInputs = [
          pkgs.imagemagick
          pkgs.jq
        ];
      }
      ''
        # Mean luminance (0-1) of the wallpaper strip under the bar on a 1920x1080 fill.
        lum=$(magick ${data.wallpaper} -resize 1920x1080^ -gravity north -extent 1920x1080 \
          -crop 1920x${
            toString (cfg.bar.gap * 2 + cfg.bar.height)
          }+0+0 -colorspace Gray -format '%[fx:mean]' info:)
        jq --argjson lum "$lum" \
          '.backdropLuminance = $lum | .label = (if $lum > 0.55 then .labelDark else .labelLight end)' \
          ${baseTheme} > $out
      '';

  panelRadius = 20;

  barPreset = {
    blur_strength = 0.0;
    lens_curve = 0.25;
    lens_smooth = 1.0;
    rim_ring = 0.9;
    edge_thickness_px = 30;
    edge_height = 30;
    refraction_strength = 1.0;
    chromatic_aberration = 0.6;
    fresnel_strength = 0.3;
    specular_strength = 0.5;
    dark = {
      tint_color = lib.fromHexString "${rm c.bg}14";
      brightness = 1.0;
      contrast = 1.0;
      saturation = 1.0;
      adaptive_dim = 0.0;
      adaptive_boost = 0.0;
      vibrancy = 0.0;
    };
  };

  presets = {
    bar = barPreset;
    panel = lib.recursiveUpdate barPreset {
      blur_strength = 1.4;
      blur_iterations = 3;
      edge_thickness_px = 24;
      edge_height = 24;
      refraction_strength = 0.8;
      dark = {
        tint_color = lib.fromHexString "${rm c.bg}a0";
        vibrancy = 0.3;
      };
    };
  };

  # Fixed shapes: glass fills each layer's box with these corners, even under transparent content.
  layers = {
    "quickshell:island" = {
      preset = "bar";
      radius = -1;
    };
    "quickshell:panel" = {
      preset = "panel";
      radius = panelRadius;
    };
    "quickshell:notification" = {
      preset = "panel";
      radius = panelRadius;
    };
    "quickshell:polkit" = {
      preset = "panel";
      radius = panelRadius;
    };
    "quickshell:osd" = {
      preset = "panel";
      radius = -1;
    };
    # Ghostty's quick terminal
    terminal = {
      preset = "panel";
      radius = 0;
    };
    vicinae = {
      preset = "panel";
      radius = panelRadius;
    };
  };

  shellctl = pkgs.writeShellApplication {
    name = "shellctl";
    runtimeInputs = [ pkgs.quickshell ];
    text = ''
      exec quickshell ipc -c shell call shell "$@"
    '';
  };

  quietNotifications = pkgs.writeShellApplication {
    name = "shell-quiet-notifications";
    runtimeInputs = [ shellctl ];
    text = ''
      dnd=$(shellctl dnd query 2>/dev/null || echo off)
      shellctl dnd on >/dev/null 2>&1 || true
      status=0
      "$@" || status=$?
      shellctl dnd "$dnd" >/dev/null 2>&1 || true
      exit "$status"
    '';
  };

  glass =
    let
      lua = lib.generators.toLua { };
    in
    pkgs.writeText "shell-glass.lua" (
      ''
        local hg = hl.plugin.hyprglass
        if not hg then
            return
        end
        hg.config(${lua { layers.enabled = true; }})
      ''
      + lib.concatStrings (lib.mapAttrsToList (name: p: "hg.preset(${lua name}, ${lua p})\n") presets)
      + lib.concatStrings (
        lib.mapAttrsToList (
          ns: l:
          "hg.layer(${lua ns}, ${
            lua {
              inherit (l) preset;
              mask_mode = "alpha";
              mask_threshold = 0.0;
              shape = {
                inset = 0;
                inherit (l) radius;
              };
            }
          })\n"
        ) layers
      )
      + "hl.window_rule(${
        lua {
          name = "wr-vicinae-glass";
          match.class = "^vicinae$";
          opacity = "0.88";
          tag = "+hyprglass_preset_panel";
        }
      })\n"
    );

  shellSource = builtins.path {
    path = ../../../../.config/quickshell/shell;
    name = "quickshell-shell";
  };
in
{
  options.desktop.shell = {
    enable = lib.mkEnableOption "the own Quickshell shell as bar";

    bar = {
      height = lib.mkOption {
        type = lib.types.ints.positive;
        default = 36;
        description = "Height of a bar island in logical px.";
      };
      gap = lib.mkOption {
        type = lib.types.ints.unsigned;
        default = 6;
        description = "Space between the screen edge and the islands in logical px.";
      };
      margin = lib.mkOption {
        type = lib.types.ints.unsigned;
        default = 8;
        description = "Space between the side islands and the screen sides in logical px.";
      };
      fill = lib.mkOption {
        type = lib.types.enum [
          "none"
          "dark"
        ];
        default = "none";
        description = "Fill drawn under the island glass.";
      };
    };

    environment = lib.mkOption {
      type = lib.types.attrsOf lib.types.str;
      default = { };
      description = "Environment variables of the shell service.";
    };
  };

  config = lib.mkIf cfg.enable {
    assertions = [
      {
        assertion = config.desktop.enable && config.desktop.environment == "hyprland";
        message = "desktop.shell requires desktop.environment = \"hyprland\".";
      }
    ];

    environment.systemPackages = [ shellctl ];

    desktop.vicinae.scripts =
      lib.mapAttrs
        (cmd: title: {
          inherit title;
          mode = "compact";
          text = ''printf '${title}: %s\n' "$(${lib.getExe shellctl} ${cmd} toggle)"'';
        })
        {
          dnd = "Do Not Disturb";
          caffeine = "Caffeine";
        }
      // {
        bar = {
          title = "Toggle Bar";
          text = "${lib.getExe shellctl} bar";
        };
      };

    desktop.idle.lockWrappers = [ (lib.getExe quietNotifications) ];

    environment.etc = {
      "quickshell/theme.json".source = theme;
      "hypr/shell-glass.lua".source = glass;
    };

    systemd.user.services.shell = {
      description = "Quickshell shell";
      wantedBy = [ "graphical-session.target" ];
      after = [ "graphical-session.target" ];
      partOf = [ "graphical-session.target" ];
      restartTriggers = [
        shellSource
        theme
      ];
      # uwsm resolves launched entries' executables against this PATH.
      path = [
        "/run/current-system/sw"
      ]
      ++ map (user: "/etc/profiles/per-user/${user}") (lib.attrNames config.home-manager.users);
      environment = {
        QS_DISABLE_FILE_WATCHER = "1";
        # Scopes inherit this unit's sandbox; services are spawned fresh by the user manager.
        UWSM_APP_UNIT_TYPE = "service";
      }
      // cfg.environment;
      serviceConfig = {
        Type = "simple";
        ExecStart = "${lib.getExe' pkgs.quickshell "quickshell"} -n -c shell";
        Restart = "on-failure";
        RestartSec = "3";

        NoNewPrivileges = true;
        RestrictSUIDSGID = true;
        ProtectSystem = "strict";
        ProtectHome = "read-only";
        PrivateTmp = true;
        InaccessiblePaths = [
          "-%h/.gnupg"
          "-%h/.password-store"
          "-%h/.local/share/keyrings"
        ];
        ReadWritePaths = [
          "%C"
          "%t"
        ];
        LockPersonality = true;
        RestrictRealtime = true;
        RestrictNamespaces = true;
        SystemCallArchitectures = "native";
      };
    };

    systemd.user.paths.shell-glass = {
      wantedBy = [ "graphical-session.target" ];
      after = [ "graphical-session.target" ];
      partOf = [ "graphical-session.target" ];
      pathConfig.PathChanged = "/etc/hypr/shell-glass.lua";
    };

    # Layer glass binds when a layer maps, so the shell remaps after Hyprland reloads the rules.
    systemd.user.services.shell-glass = {
      description = "Reload shell glass rules";
      serviceConfig = {
        Type = "oneshot";
        ExecStart = [
          "${lib.getExe' config.programs.hyprland.package "hyprctl"} reload"
          "${lib.getExe' pkgs.systemd "systemctl"} --user try-restart shell.service"
        ];
      };
    };

    home-manager.sharedModules = [
      (hm: {
        xdg.configFile."quickshell/shell".source =
          hm.config.lib.dotfiles.fromRepo ".config/quickshell/shell";
      })
    ];
  };
}

{
  config,
  pkgs,
  lib,
  inputs,
  ...
}:
let
  cosmic-greeter = pkgs.cosmic-greeter.overrideAttrs (old: {
    patches = (old.patches or [ ]) ++ [ ./cosmic-greeter-hide-keyboard.patch ];
  });

  greeterSessions = pkgs.runCommand "greeter-sessions" { } ''
    mkdir -p $out/share/wayland-sessions
    sed -e 's/^Name=.*/Name=Hyprland/' \
      -e 's|^Exec=|Exec=${lib.getExe' pkgs.coreutils "env"} UWSM_SILENT_START=1 |' \
      ${config.services.displayManager.sessionData.desktops}/share/wayland-sessions/hyprland-uwsm.desktop \
      > $out/share/wayland-sessions/hyprland-uwsm.desktop
  '';

  hyprglass-plugin = pkgs.hyprlandPlugins.mkHyprlandPlugin {
    pluginName = "hyprglass";
    version = "1.2.0";
    src = inputs.hyprglass;
    patches = [ ./hyprglass-lens-curve.patch ];

    nativeBuildInputs = [ pkgs.wayland-scanner ];
    makeFlags = [ "HYPRGLASS_VERSION=${hyprglass-plugin.version}" ];

    installPhase = ''
      runHook preInstall
      mkdir -p $out/lib
      cp hyprglass.so $out/lib/libhyprglass.so
      runHook postInstall
    '';

    meta = {
      description = "Liquid-glass blur, refraction and specular for windows and layer surfaces";
      homepage = "https://github.com/hyprnux/hyprglass";
      license = lib.licenses.bsd3;
      platforms = lib.platforms.linux;
    };
  };

  # Expects the setcap gpu-screen-recorder wrapper from programs.gpu-screen-recorder on PATH.
  record-toggle = pkgs.writeShellApplication {
    name = "record-toggle";
    runtimeInputs = with pkgs; [
      config.programs.hyprland.package
      coreutils
      jq
      slurp
    ];
    text = builtins.readFile ./record-toggle.sh;
  };
in
lib.mkIf (config.desktop.enable && config.desktop.environment == "hyprland") {
  environment.etc."hypr/xdph.conf".text = inputs.home-manager.lib.hm.generators.toHyprconf {
    attrs.screencopy.max_fps = 60;
  };

  environment.etc."hypr/plugins.lua".text = ''
    hl.plugin.load("${hyprglass-plugin}/lib/libhyprglass.so")
  '';

  environment.etc."hypr/workspaces.lua".text =
    lib.optionalString (config.desktop.primaryMonitor != "")
      ''
        hl.workspace_rule(${
          lib.generators.toLua { } {
            workspace = "1";
            monitor = config.desktop.primaryMonitor;
            default = true;
          }
        })
      '';

  programs.hyprland = {
    enable = true;
    withUWSM = true;
  };

  programs.gpu-screen-recorder.enable = true;

  xdg.portal = {
    extraPortals = [ pkgs.xdg-desktop-portal-gtk ];
    config.common.default = [
      "hyprland"
      "gtk"
    ];
  };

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
          --set XDG_DATA_DIRS ${greeterSessions}/share:${config.desktop.cosmicTheme}/share
      '';
      inherit (cosmic-greeter) meta;
    };
  };

  location.provider = "geoclue2";

  home-manager.sharedModules = [
    {
      services.gammastep = {
        enable = true;
        provider = "geoclue2";
        temperature = {
          day = 6500;
          night = 3000;
        };
        settings.general.adjustment-method = "wayland";
      };
      services.hyprpolkitagent.enable = !config.desktop.shell.enable;
    }
  ];

  services.geoclue2.appConfig.gammastep = {
    isAllowed = true;
    isSystem = true;
  };

  # Ahead of papirus so tela/gnome-themes win the shared icon dirs in system-path.
  environment.systemPackages = lib.mkOrder 200 (
    with pkgs;
    [
      hyprpaper
      hyprpicker
      hyprshot

      brightnessctl
      playerctl
      gpu-screen-recorder-gtk
      record-toggle

      nwg-look
      gnome-themes-extra
      adwaita-icon-theme
      materia-theme
      tela-circle-icon-theme
    ]
  );

  systemd.user.services.hyprpaper = {
    description = "Hyprpaper wallpaper daemon";
    wantedBy = [ "graphical-session.target" ];
    after = [ "graphical-session.target" ];
    partOf = [ "graphical-session.target" ];
    serviceConfig = {
      Type = "simple";
      ExecStart = "${lib.getExe pkgs.hyprpaper} -c /etc/hypr/hyprpaper.conf";
      Restart = "on-failure";
    };
  };

  systemd.user.paths.hyprpaper-theme = {
    wantedBy = [ "graphical-session.target" ];
    after = [ "graphical-session.target" ];
    partOf = [ "graphical-session.target" ];
    pathConfig.PathChanged = "/etc/hypr/hyprpaper.conf";
  };

  systemd.user.services.hyprpaper-theme = {
    description = "Restart hyprpaper on theme change";
    serviceConfig = {
      Type = "oneshot";
      ExecStart = "${lib.getExe' pkgs.systemd "systemctl"} --user restart hyprpaper.service";
    };
  };

}

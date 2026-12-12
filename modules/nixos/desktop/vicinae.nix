{
  config,
  lib,
  pkgs,
  ...
}:
let
  c = config.theming.colors;
  cfg = config.desktop.vicinae;

  scriptCommand =
    name: s:
    pkgs.writeShellApplication {
      inherit name;
      inheritPath = false;
      text =
        lib.concatMapStrings (l: "# @vicinae.${l}\n") [
          "schemaVersion 1"
          "title ${s.title}"
          "mode ${s.mode}"
          "packageName Dotfiles"
        ]
        + s.text;
    };

  scripts = pkgs.linkFarm "vicinae-scripts" (
    lib.mapAttrsToList (name: s: {
      inherit name;
      path = lib.getExe (scriptCommand name s);
    }) cfg.scripts
  );
in
{
  options.desktop.vicinae.scripts = lib.mkOption {
    type = lib.types.attrsOf (
      lib.types.submodule {
        options = {
          title = lib.mkOption {
            type = lib.types.str;
            description = "Name shown in the launcher.";
          };
          mode = lib.mkOption {
            type = lib.types.enum [
              "silent"
              "compact"
              "inline"
              "fullOutput"
              "terminal"
            ];
            default = "silent";
            description = "How the launcher shows the script's output.";
          };
          text = lib.mkOption {
            type = lib.types.lines;
            description = "Bash body of the script.";
          };
        };
      }
    );
    default = { };
    description = "Script commands searchable in Vicinae.";
  };

  config = lib.mkIf config.desktop.shell.enable {
    home-manager.sharedModules = [
      (hm: {
        xdg.dataFile."vicinae/scripts/dotfiles" = lib.mkIf (cfg.scripts != { }) { source = scripts; };
        programs.vicinae = {
          enable = true;
          systemd.enable = true;
          mutableSettings = true;
          themes.dotfiles = {
            meta = {
              version = 1;
              name = "Dotfiles";
              description = "Palette of the active theme";
              variant = "dark";
              inherits = "vicinae-dark";
            };
            colors = {
              core = {
                background = c.bg;
                foreground = c.fg;
                secondary_background = c.black;
                border = c.brightBlack;
                inherit (config.theming) accent;
              };
              accents = {
                inherit (c)
                  blue
                  green
                  magenta
                  red
                  yellow
                  cyan
                  ;
                orange = c.brightYellow;
                purple = c.brightMagenta;
              };
            };
          };
          settings = {
            telemetry.system_info = false;
            updates.show_notice = false;
            tray.enabled = false;
            escape_key_behavior = "close_window";
            close_on_focus_loss = true;
            pop_to_root_on_close = true;
            font.normal.family = config.theming.fonts.sansSerif.name;
            theme.dark.name = "dotfiles";
            launcher_window = {
              opacity = 0.55;
              material = "blur";
              # Matches the hyprglass shape the shell module gives the vicinae layer.
              rounding = 20;
              client_side_decorations = {
                enabled = true;
                border_width = 0;
                shadow_size = 0;
              };
              layer_shell = {
                enabled = true;
                keyboard_interactivity = "on_demand";
                layer = "overlay";
              };
            };
            favorites = [ "clipboard:history" ];
            providers.files.preferences =
              let
                home = hm.config.home.homeDirectory;
              in
              {
                indexingPaths = [ home ];
                # Exact absolute directories; vicinae has no extension or glob excludes.
                excludedIndexingPaths = map (p: "${home}/${p}") [
                  ".codex/.tmp"
                  ".config/Code"
                  ".config/chromium-headless"
                  ".config/discord"
                  ".config/discordcanary"
                  ".config/mozilla"
                  ".cursor"
                  ".cursor-server"
                  ".local/share/Steam"
                  ".local/share/nvim"
                  ".local/share/uv"
                  ".local/share/waydroid"
                  ".mozilla"
                  ".vscode"
                  ".vscode-server"
                ];
              };
          };
        };
      })
    ];
  };
}

{ config, lib, ... }:
let
  c = config.theming.colors;
in
lib.mkIf config.desktop.shell.enable {
  home-manager.sharedModules = [
    (hm: {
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
}

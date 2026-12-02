{ config, ... }:
let
  monoFont = config.stylix.fonts.monospace.name;
in
{
  home-manager.sharedModules = [
    (
      {
        config,
        lib,
        pkgs,
        ...
      }:
      let
        inherit (config.lib.dotfiles) fromRepo;
        recursive = !config.dotfiles.mutable;
        c = config.theming.colors;

        configEntries = [
          "hypr"
        ];

        vscodeTheme = pkgs.fetchFromGitHub {
          owner = "MGross21";
          repo = "vscode-tomorrow-night-burns";
          rev = "fa722503c82a455c4131071a0b101aeecbb68313";
          hash = "sha256-S9wYaZfxSTvdhmMF4kWwBkV0b6drs0ekEg5blG1S5hU=";
        };
      in
      {
        programs.zathura = {
          enable = true;
          options = {
            font = "${monoFont} 11";
            selection-clipboard = "clipboard";
            default-bg = c.bg;
            default-fg = c.fg;
            statusbar-bg = c.black;
            statusbar-fg = c.fg;
            inputbar-bg = c.bg;
            inputbar-fg = c.fg;
            notification-bg = c.bg;
            notification-fg = c.fg;
            notification-error-bg = c.bg;
            notification-error-fg = c.red;
            notification-warning-bg = c.bg;
            notification-warning-fg = c.yellow;
            highlight-color = c.yellow;
            highlight-active-color = config.theming.accent;
            index-bg = c.bg;
            index-fg = c.fg;
            index-active-bg = c.selection;
            index-active-fg = c.selectedText;
            recolor-lightcolor = c.bg;
            recolor-darkcolor = c.fg;
          };
        };

        xdg.configFile = lib.genAttrs configEntries (name: {
          source = fromRepo ".config/${name}";
          inherit recursive;
        });

        home.file = {
          "Pictures/wallpapers" = {
            source = fromRepo "Pictures/wallpapers";
            inherit recursive;
          };
          "Pictures/profiles" = {
            source = fromRepo "Pictures/profiles";
            inherit recursive;
          };
          ".vscode/extensions/alii.vscode-tomorrow-night-burns-master".source = vscodeTheme;
        };

        # VS Code rewrites argv.json in place, so it cannot be a store symlink.
        home.activation.vscodeArgvJson = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
          argv="${config.xdg.configHome}/Code/argv.json"
          run rm -f "$argv"
          run mkdir -p "$(dirname "$argv")"
          run install -m 0600 ${pkgs.writeText "vscode-argv.json" ''
            {
              "password-store": "gnome-libsecret"
            }
          ''} "$argv"
        '';
      }
    )
  ];
}

{ config, lib, ... }:
let
  c = lib.mapAttrs (_: lib.removePrefix "#") config.theming.colors;
  load = [
    c.green
    c.brightYellow
    c.red
  ];
in
lib.mkIf (config.apps.enable && config.apps.gaming.enable) {
  home-manager.sharedModules = [
    {
      programs.mangohud = {
        enable = true;
        settings = {
          text_color = c.fg;
          text_outline_color = c.bg;
          background_color = c.bg;
          gpu_color = c.green;
          cpu_color = c.blue;
          vram_color = c.cyan;
          ram_color = c.magenta;
          io_color = c.brightYellow;
          engine_color = c.magenta;
          wine_color = c.magenta;
          media_player_color = c.fg;
          battery_color = c.white;
          frametime_color = c.green;
          gpu_load_color = load;
          cpu_load_color = load;
          fps_color = lib.reverseList load;
        };
      };
    }
  ];
}

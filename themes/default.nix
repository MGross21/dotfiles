let
  wallpaperOf =
    file:
    builtins.path {
      path = ../Pictures/wallpapers + "/${file}";
      name = file;
    };
in
{
  tomorrow-night-burns =
    let
      colors = import ./tomorrow-night-burns.nix;
    in
    {
      inherit colors;
      accent = colors.blue;
      yaml = ./tomorrow-night-burns.yaml;
      wallpaper = wallpaperOf "windows11_red.png";
      nvim = "tomorrow-night-burns";
      ghostty = "Tomorrow Night Burns";
      folders = "red";
      lyAccent = "#7f0000";
      qs = {
        good = colors.green;
        warn = colors.yellow;
        urgent = colors.badge;
      };
    };
  tokyo-night =
    let
      colors = import ./tokyo-night.nix;
    in
    {
      inherit colors;
      accent = colors.blue;
      yaml = ./tokyo-night.yaml;
      wallpaper = wallpaperOf "cosmic_bg.jpg";
      nvim = "tokyonight-storm";
      ghostty = "TokyoNight";
      folders = "blue";
      lyAccent = "#00007f";
      qs = {
        good = colors.green;
        warn = colors.yellow;
        urgent = colors.red;
      };
    };
  osaka-jade =
    let
      colors = import ./osaka-jade.nix;
    in
    {
      inherit colors;
      accent = colors.cyan;
      yaml = ./osaka-jade.yaml;
      wallpaper = wallpaperOf "green_jade.jpg";
      nvim = "bamboo";
      # No built-in Ghostty theme; modules/home/ghostty.nix generates one from colors.
      ghostty = null;
      folders = "teal";
      lyAccent = "#007f00";
      qs = {
        good = colors.green;
        warn = colors.brightYellow;
        urgent = colors.red;
      };
    };
}

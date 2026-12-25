{ config, lib, ... }:
let
  c = config.theming.colors;
  inherit (config.theming) accent;
in
lib.mkIf (config.desktop.enable && config.desktop.environment == "hyprland") {
  home-manager.sharedModules = [
    {
      services.cliphist.enable = true;

      services.clipse = {
        enable = true;
        theme = {
          useCustomTheme = true;
          TitleFore = c.bg;
          TitleBack = accent;
          TitleInfo = c.blue;
          NormalTitle = c.fg;
          DimmedTitle = c.brightBlack;
          SelectedTitle = accent;
          NormalDesc = c.brightBlack;
          DimmedDesc = c.brightBlack;
          SelectedDesc = accent;
          StatusMsg = c.green;
          PinIndicatorColor = c.brightYellow;
          SelectedBorder = accent;
          SelectedDescBorder = accent;
          FilteredMatch = c.fg;
          FilterPrompt = c.green;
          FilterInfo = c.blue;
          FilterText = c.fg;
          FilterCursor = c.cursor;
          HelpKey = c.white;
          HelpDesc = c.brightBlack;
          PageActiveDot = accent;
          PageInactiveDot = c.brightBlack;
          DividerDot = accent;
          PreviewedText = c.fg;
          PreviewBorder = accent;
        };
      };
    }
  ];
}

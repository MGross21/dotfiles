{
  config,
  lib,
  pkgs,
  inputs,
  ...
}:
let
  c = config.theming.colors;
  inherit (inputs.nix-colorizer) hex oklch;
  inherit (import ./_color.nix { inherit inputs lib; })
    fit
    fitOn
    isDark
    mix
    ;

  lightness = h: (hex.to.oklch h).L;
  # Caps chroma so only the accent carries hue.
  neutral =
    maxC: L: h:
    let
      o = hex.to.oklch h;
    in
    lib.toLower (
      oklch.to.hex (
        o
        // {
          inherit L;
          C = lib.min o.C maxC;
        }
      )
    );
  paper = neutral 0.004;
  ink = neutral 0.02;

  roles =
    { bg, fg }:
    let
      dark = isDark bg;
      step = mix bg fg;
      sidebar = if dark then mix bg "#000000" 0.3 else step 0.035;
      lift = t: if dark then step t else mix bg "#ffffff" 0.8;
      raised = step 0.08;
      text = fit 85 raised fg;
      muted = fitOn (if dark then 50 else 68) [ raised sidebar ] (step 0.55);
      accent = fit (if dark then 45 else 70) bg config.theming.accent;
      onAccent = if dark then bg else "#ffffff";
      accentWash = mix bg accent 0.14;
      accentText = fitOn (if dark then 60 else 70) [ raised accentWash ] accent;
      match = mix bg accent 0.3;
    in
    {
      canvas = bg;
      chrome = bg;
      toolbar = bg;
      toolbarForeground = text;
      toolbarBorder = step 0.08;
      toolbarControl = step 0.04;
      toolbarControlForeground = text;
      toolbarControlHover = raised;

      surface = lift 0.035;
      surfaceRaised = lift 0.05;
      surfaceOverlay = lift 0.06;
      codeBackground = step 0.035;
      codeForeground = text;
      inherit text;
      textMuted = muted;
      mutedForeground = muted;
      placeholder = muted;
      secondaryLabel = muted;
      iconMuted = muted;
      border = step 0.11;
      input = step 0.15;

      muted = step 0.05;
      secondary = raised;
      secondaryForeground = text;
      accentSurface = raised;
      accentSurfaceForeground = text;
      messageSurface = raised;
      messageForeground = text;

      inherit accent;
      accentForeground = onAccent;
      focus = accent;
      messageAction = accent;
      messageActionForeground = onAccent;
      messageActionHover = mix accent fg 0.15;
      update = accent;
      updateForeground = accentText;
      updateSurface = accentWash;
      searchMatchBackground = match;
      searchMatchForeground = fit 75 match fg;
      searchMatchActiveBackground = accent;
      searchMatchActiveForeground = onAccent;

      inherit sidebar;
      sidebarForeground = text;
      sidebarMutedForeground = muted;
      sidebarControlSurface = lift 0.05;
      sidebarRowHover = step 0.04;
      sidebarRowActive = step 0.07;
      sidebarRowSelected = step 0.09;
      sidebarBorder = step 0.07;

      terminalBackground = bg;
      terminalForeground = fg;
      terminalCursor = if dark then c.cursor else accent;
      terminalSelection = step 0.22;
      terminalScrollbar = step 0.18;
      terminalScrollbarHover = step 0.3;
    };

  dark = roles {
    bg = paper (lightness c.bg) c.bg;
    fg = ink (lightness c.fg) c.fg;
  };
  light = roles {
    bg = paper 0.97 c.bg;
    fg = ink 0.27 c.bg;
  };
  # T3 has no link role.
  link = selector: color: "${selector} .chat-markdown a { color: ${color} !important; }";
  theme = (pkgs.formats.json { }).generate "t3code-nixos-theme.json" {
    name = "System";
    appearance = "dark";
    inherit (dark) canvas accent;
    colors = dark;
    variants = { inherit light; };
    css = lib.concatLines [
      (link ".dark" dark.updateForeground)
      (link ":root:not(.dark)" light.updateForeground)
    ];
  };
  t3 = lib.getExe' pkgs.t3code "t3";
  jq = lib.getExe pkgs.jq;
in
{
  # Must be a regular file; T3 ignores symlinked themes.
  home-manager.sharedModules = lib.mkIf config.apps.enable [
    (
      { lib, ... }:
      {
        home.activation.t3codeTheme = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
          dir="$HOME/.t3/userdata/themes"
          run install -Dm644 ${theme} "$dir/.nixos.json.tmp"
          run mv -f "$dir/.nixos.json.tmp" "$dir/nixos.json"
          if [ "$(${jq} -r .defaultTheme "$HOME/.t3/userdata/settings.json" 2>/dev/null)" != nixos ]; then
            run ${t3} theme set nixos
          fi
        '';
      }
    )
  ];
}

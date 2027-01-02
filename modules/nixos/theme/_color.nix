{ inputs, lib }:
let
  math = import "${inputs.nix-colorizer}/src/utils/math.nix";
  inherit (inputs.nix-colorizer) hex srgb;
  lower = lib.toLower;
  abs = x: if x < 0 then -x else x;
  pow = x: e: if x <= 0 then 0.0 else math.powFloat x e;

  luminance =
    h:
    let
      s = hex.to.srgb h;
    in
    0.2126729 * pow s.r 2.4 + 0.7151522 * pow s.g 2.4 + 0.072175 * pow s.b 2.4;
  isDark = h: luminance h < 0.18;
  # APCA 0.0.98G |Lc|
  contrast =
    text: bg:
    let
      soft = y: if y >= 0.022 then y else y + pow (0.022 - y) 1.414;
      t = soft (luminance text);
      b = soft (luminance bg);
      s = 1.14 * (if b > t then pow b 0.56 - pow t 0.57 else pow b 0.65 - pow t 0.62);
    in
    if abs s < 0.1 then 0 else (abs s - 0.027) * 100;
  fit =
    target: bg: h:
    let
      shift = if isDark bg then hex.lighten else hex.darken;
      go =
        d:
        let
          x = lower (shift h d);
        in
        if d >= 1 || contrast x bg >= target then x else go (d + 0.02);
    in
    if contrast h bg >= target then h else go 0.02;
  fitOn =
    target: bgs: h:
    lib.foldl' (x: bg: fit target bg x) h bgs;
  # sRGB, so neutral endpoints add no hue.
  mix =
    a: b: t:
    let
      x = hex.to.srgb a;
      y = hex.to.srgb b;
    in
    lower (srgb.to.hex (lib.mapAttrs (n: v: v + (y.${n} - v) * t) x));
in
{
  inherit
    abs
    fit
    fitOn
    isDark
    mix
    ;
}

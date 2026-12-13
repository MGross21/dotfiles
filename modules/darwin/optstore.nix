{
  config,
  lib,
  pkgs,
  ...
}:
let
  inherit (lib)
    concatMapStringsSep
    concatStrings
    filterAttrs
    hasPrefix
    mapAttrsToList
    optionalString
    ;

  hm = config.home-manager.users.${config.user.name};

  stripNulls =
    v:
    if builtins.isAttrs v then
      lib.mapAttrs (_: stripNulls) (filterAttrs (_: x: x != null) v)
    else if builtins.isList v then
      map stripNulls v
    else
      v;

  toTOML =
    value:
    let
      key = k: if builtins.match "[A-Za-z0-9_-]+" k != null then k else builtins.toJSON k;
      inline =
        v:
        if builtins.isAttrs v then
          "{ ${lib.concatStringsSep ", " (mapAttrsToList (k: x: "${key k} = ${inline x}") v)} }"
        else if builtins.isList v then
          "[ ${concatMapStringsSep ", " inline v} ]"
        else
          builtins.toJSON v;
      section =
        path: attrs:
        let
          plain = filterAttrs (_: v: !builtins.isAttrs v) attrs;
          tables = filterAttrs (_: builtins.isAttrs) attrs;
        in
        optionalString (path != [ ]) "[${concatMapStringsSep "." key path}]\n"
        + concatStrings (mapAttrsToList (k: v: "${key k} = ${inline v}\n") plain)
        + concatStrings (mapAttrsToList (k: v: "\n" + section (path ++ [ k ]) v) tables);
      clean = stripNulls value;
      text = section [ ] clean;
    in
    assert builtins.fromTOML text == clean;
    text;

  renderValue =
    drv:
    let
      value = if builtins.isString drv.value then builtins.fromJSON drv.value else drv.value;
      cmd = drv.buildCommand or "";
    in
    if lib.hasInfix "toml" cmd then toTOML value else builtins.toJSON (stripNulls value);

  outOfStoreTarget =
    drv: builtins.match "ln -s '?([^']*)'? \\$out[[:space:]]*" (drv.buildCommand or "");

  isDrv = v: builtins.isAttrs v && v ? drvPath;

  fileEntry =
    f:
    let
      src = f.source;
      exec = if f.executable != null then f.executable else src.executable or false;
      text = t: {
        type = "text";
        text = t;
        executable = exec;
      };
      link = target: {
        type = "symlink";
        inherit target;
      };
    in
    if f.text != null then
      text f.text
    else if isDrv src && src ? text && (src.destination or "") == "" then
      text src.text
    else if isDrv src && src ? value then
      text (renderValue src)
    else if isDrv src && outOfStoreTarget src != null then
      link (lib.head (outOfStoreTarget src))
    else if builtins.isString src && hasPrefix builtins.storeDir src then
      link src
    else if builtins.isPath src && builtins.readFileType src == "regular" then
      text (builtins.readFile src)
    else
      null;

  enabledFiles = filterAttrs (
    _: f: f.enable && f.target != "Library/Fonts/.home-manager-fonts-version"
  ) hm.home.file;
  rendered = lib.mapAttrs' (_: f: {
    name = lib.removePrefix "./" f.target;
    value = fileEntry f;
  }) enabledFiles;

  isTextDrv = p: p ? text && p ? destination;
  packages = lib.filter (p: !lib.hasPrefix "darwin-" (p.name or "") && (p.name or "") != "brew") (
    hm.home.packages ++ config.environment.systemPackages
  );

  aerospace = config.services.aerospace;
  regenerated = lib.optional (aerospace.enable && aerospace.settings != { }) {
    path = ((pkgs.formats.toml { }).generate "aerospace.toml" (stripNulls aerospace.settings)).outPath;
    destination = "";
    text = toTOML aerospace.settings;
    executable = false;
  };
in
{
  options.optstore.manifest = lib.mkOption {
    type = lib.types.attrsOf lib.types.anything;
    readOnly = true;
    description = "Evaluation-only description of the user environment: package store paths, home files, launch agents, defaults scripts, font packages and Brewfile.";
  };

  config.optstore.manifest = {
    home = config.users.users.${config.user.name}.home;
    packages = map (p: p.outPath) (lib.filter (p: !isTextDrv p) packages);
    generated =
      lib.unique (
        map (p: {
          path = p.outPath;
          inherit (p) destination text;
          executable = p.executable or false;
        }) (lib.filter isTextDrv (packages ++ [ hm.home.sessionVariablesPackage ]))
      )
      ++ regenerated;
    files = filterAttrs (_: v: v != null) rendered;
    unresolved = lib.attrNames (filterAttrs (_: v: v == null) rendered);
    launchAgents =
      lib.mapAttrs (_: a: a.text) (filterAttrs (_: a: a.enable) config.environment.userLaunchAgents)
      // lib.mapAttrs' (_: a: {
        name = "${a.config.Label}.plist";
        value = lib.generators.toPlist { escape = true; } a.config;
      }) (filterAttrs (_: a: a.enable) hm.launchd.agents);
    defaults = {
      user =
        lib.replaceStrings
          [ ''launchctl asuser "$(id -u -- ${config.user.name})" sudo --user=${config.user.name} -- '' ]
          [ "" ]
          config.system.activationScripts.userDefaults.text;
      system = config.system.activationScripts.defaults.text;
    };
    fonts = map (p: p.outPath) config.fonts.packages;
    brewfile = config.homebrew.brewfile;
  };
}

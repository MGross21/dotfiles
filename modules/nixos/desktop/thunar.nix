{
  config,
  lib,
  pkgs,
  ...
}:
let
  script =
    name: runtimeInputs: text:
    lib.getExe (pkgs.writeShellApplication { inherit name runtimeInputs text; });

  copyPath = script "thunar-copy-path" [ pkgs.wl-clipboard pkgs.libnotify ] ''
    wl-copy -- "$(printf '%s\n' "$@")"
    notify-send -a Thunar "Copied $# path(s)"
  '';

  setWallpaper = script "thunar-set-wallpaper" [ pkgs.libnotify ] ''
    hyprctl hyprpaper wallpaper ",$1"
    notify-send -a Thunar "Wallpaper set" "$(basename "$1")"
  '';

  checksum = script "thunar-checksum" [ pkgs.wl-clipboard pkgs.libnotify ] ''
    sums=$(cd "$(dirname "$1")" && sha256sum -- "''${@##*/}")
    wl-copy -- "$sums"
    notify-send -a Thunar "SHA-256 (copied)" "$sums"
  '';

  convert = script "thunar-image-convert" [ pkgs.imagemagick pkgs.libnotify ] ''
    ext=$1
    shift
    for f in "$@"; do
      magick "$f" "''${f%.*}.$ext"
    done
    notify-send -a Thunar "Converted $# image(s) to $ext"
  '';

  resize = script "thunar-image-resize" [ pkgs.imagemagick pkgs.libnotify ] ''
    for f in "$@"; do
      magick "$f" -resize 50% "''${f%.*}-half.''${f##*.}"
    done
    notify-send -a Thunar "Resized $# image(s) to 50%"
  '';

  optimize =
    script "thunar-image-optimize"
      [
        pkgs.oxipng
        pkgs.jpegoptim
        pkgs.libnotify
      ]
      ''
        for f in "$@"; do
          case "''${f,,}" in
            *.png) oxipng -q -o 4 --strip safe -- "$f" ;;
            *.jpg | *.jpeg) jpegoptim -q --strip-all -- "$f" ;;
          esac
        done
        notify-send -a Thunar "Optimized $# image(s)"
      '';

  actions = [
    {
      id = "terminal";
      name = "Open Terminal Here";
      icon = "utilities-terminal";
      command = "ghostty --working-directory=%f";
      dirs = true;
      accel = "<Primary><Alt>t";
    }
    {
      id = "yazi";
      name = "Open in Yazi";
      icon = "system-file-manager";
      command = "ghostty --working-directory=%f -e yazi";
      dirs = true;
      accel = "<Primary><Alt>y";
    }
    {
      id = "code";
      name = "Open in VS Code";
      icon = "vscode";
      command = "code %F";
      dirs = true;
      types = [
        "text-files"
        "other-files"
      ];
      accel = "<Primary><Alt>c";
    }
    {
      id = "nvim";
      name = "Edit in Neovim";
      icon = "nvim";
      command = "ghostty -e nvim %F";
      types = [ "text-files" ];
      accel = "<Primary><Alt>e";
    }
    {
      id = "nvim-source";
      name = "Edit in Neovim";
      icon = "nvim";
      command = "ghostty -e nvim %F";
      patterns = "*.json;*.yaml;*.yml;*.toml;*.sh;*.js;*.sql;*.conf;*.ini;*.desktop";
      types = [ "other-files" ];
    }
    {
      id = "diff";
      name = "Compare in Neovim";
      icon = "nvim";
      command = "ghostty -e nvim -d %F";
      range = "2-3";
      types = [
        "text-files"
        "other-files"
      ];
    }
    {
      id = "pdf";
      name = "Merge / Split / Rotate PDF";
      icon = "application-pdf";
      command = "${lib.getExe pkgs.pdfarranger} %F";
      patterns = "*.pdf;*.PDF";
      types = [ "other-files" ];
    }
    {
      id = "table";
      name = "Query as Table";
      icon = "x-office-spreadsheet";
      command = "ghostty -e tw %F";
      patterns = "*.csv;*.tsv;*.parquet;*.json;*.jsonl;*.arrow;*.avro;*.sqlite;*.sqlite3;*.db;*.xlsx";
      types = [
        "text-files"
        "other-files"
      ];
    }
    {
      id = "mesh";
      name = "Open in MeshLab";
      icon = "applications-graphics";
      command = "${lib.getExe pkgs.meshlab} %F";
      patterns = "*.stl;*.STL;*.obj;*.ply;*.off;*.3mf;*.dae;*.glb;*.gltf";
      types = [
        "text-files"
        "other-files"
      ];
    }
    {
      id = "hex";
      name = "Open in Hex Editor";
      icon = "imhex";
      command = "${lib.getExe' pkgs.imhex "imhex"} %F";
      types = [
        "audio-files"
        "image-files"
        "text-files"
        "video-files"
        "other-files"
      ];
    }
    {
      id = "trim";
      name = "Trim Video";
      icon = "org.gnome.gitlab.YaLTeR.VideoTrimmer";
      command = "${lib.getExe pkgs.video-trimmer} %f";
      types = [ "video-files" ];
    }
    {
      id = "write-image";
      name = "Write Image to Disk";
      icon = "drive-removable-media";
      command = "${lib.getExe' pkgs.gnome-disk-utility "gnome-disks"} --restore-disk-image %f";
      patterns = "*.iso;*.ISO;*.img";
      types = [ "other-files" ];
    }
    {
      id = "copy-path";
      name = "Copy Path";
      icon = "edit-copy";
      command = "${copyPath} %F";
      dirs = true;
      types = [
        "audio-files"
        "image-files"
        "text-files"
        "video-files"
        "other-files"
      ];
      accel = "<Primary><Shift>c";
    }
    {
      id = "checksum";
      name = "SHA-256 Checksum";
      icon = "security-high";
      command = "${checksum} %F";
      types = [
        "audio-files"
        "image-files"
        "text-files"
        "video-files"
        "other-files"
      ];
    }
    {
      id = "wallpaper";
      name = "Set as Wallpaper";
      icon = "preferences-desktop-wallpaper";
      command = "${setWallpaper} %f";
      range = "1";
      types = [ "image-files" ];
      accel = "<Primary><Alt>w";
    }
    {
      id = "to-png";
      name = "Convert to PNG";
      submenu = "Image";
      icon = "image-x-generic";
      command = "${convert} png %F";
      types = [ "image-files" ];
    }
    {
      id = "to-jpg";
      name = "Convert to JPEG";
      submenu = "Image";
      icon = "image-x-generic";
      command = "${convert} jpg %F";
      types = [ "image-files" ];
    }
    {
      id = "to-webp";
      name = "Convert to WebP";
      submenu = "Image";
      icon = "image-x-generic";
      command = "${convert} webp %F";
      types = [ "image-files" ];
    }
    {
      id = "resize";
      name = "Resize to 50%";
      submenu = "Image";
      icon = "transform-scale";
      command = "${resize} %F";
      types = [ "image-files" ];
    }
    {
      id = "optimize";
      name = "Optimize (lossless)";
      submenu = "Image";
      icon = "image-x-generic";
      command = "${optimize} %F";
      patterns = "*.png;*.jpg;*.jpeg;*.PNG;*.JPG;*.JPEG";
      types = [ "image-files" ];
    }
  ]
  ++ lib.optional config.programs.localsend.enable {
    id = "localsend";
    name = "Send with LocalSend";
    icon = "localsend";
    command = "${lib.getExe config.programs.localsend.package} %F";
    dirs = true;
    types = [
      "audio-files"
      "image-files"
      "text-files"
      "video-files"
      "other-files"
    ];
  };

  ucaXml = (pkgs.formats.xml { }).generate "uca.xml" {
    actions.action = map (
      a:
      {
        inherit (a) icon name command;
        submenu = a.submenu or "";
        unique-id = a.id;
        description = a.name;
        range = a.range or "*";
        patterns = a.patterns or "*";
      }
      // lib.optionalAttrs (a.dirs or false) { directories = null; }
      // lib.genAttrs (a.types or [ ]) (_: null)
    ) actions;
  };

  accels = lib.concatMapStrings (a: ''
    (gtk_accel_path "<Actions>/ThunarActions/uca-action-${a.id}" "${a.accel}")
  '') (lib.filter (a: a ? accel) actions);
in
lib.mkIf config.desktop.enable {
  programs.thunar = {
    enable = true;
    plugins = with pkgs; [
      thunar-volman
      thunar-archive-plugin
      thunar-media-tags-plugin
      thunar-vcs-plugin
      thunar-shares-plugin
    ];
  };

  systemd.user.services.thunar = {
    enableDefaultPath = false; # inherits the session PATH
    wantedBy = [ "graphical-session.target" ];
    partOf = [ "graphical-session.target" ];
    after = [ "graphical-session.target" ];
  };

  environment.systemPackages = [
    pkgs.file-roller # backend for thunar-archive-plugin
    pkgs.thunar-volman # Thunar execs it by name
  ];

  services.tumbler.enable = true;
  programs.gdk-pixbuf.modulePackages = with pkgs; [
    webp-pixbuf-loader
    libavif
    libheif.lib
    libjxl
  ];

  # Terminal for Terminal=true desktop entries.
  xdg.terminal-exec = {
    enable = true;
    settings.default = [ "com.mitchellh.ghostty.desktop" ];
  };

  home-manager.sharedModules = [
    {
      xfconf.settings.thunar = {
        last-show-hidden = true;
        misc-image-preview-mode = "THUNAR_IMAGE_PREVIEW_MODE_EMBEDDED";
        misc-thumbnail-mode = "THUNAR_THUMBNAIL_MODE_ALWAYS";
        misc-folders-first = true;
        misc-single-click = false;
        misc-exec-shell-scripts-by-default = "THUNAR_EXECUTE_SHELL_SCRIPT_ASK";
        misc-middle-click-in-tab = true;
        misc-full-path-in-tab-title = true;
        misc-date-style = "THUNAR_DATE_STYLE_YYYYMMDD";
        misc-confirm-close-multiple-tabs = true;
      };

      # Thunar replaces these symlinks on save; force reclaims them.
      xdg.configFile = {
        "Thunar/uca.xml" = {
          source = ucaXml;
          force = true;
        };
        "Thunar/accels.scm" = {
          text = accels;
          force = true;
        };
      };
    }
  ];
}

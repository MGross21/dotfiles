{
  config,
  lib,
  pkgs,
  ...
}:
let
  assoc = app: types: lib.genAttrs types (_: app);

  tabiewDesktop = pkgs.makeDesktopItem {
    name = "tabiew";
    desktopName = "Tabiew";
    comment = "View and query tabular data";
    exec = "tw %F";
    icon = "x-office-spreadsheet";
    terminal = true;
    categories = [
      "Utility"
      "Viewer"
    ];
    mimeTypes = tableTypes;
  };
  tableTypes = [
    "text/csv"
    "text/tab-separated-values"
    "application/vnd.apache.parquet"
  ];
in
lib.mkIf config.desktop.enable {
  programs.gnome-disks.enable = true;

  environment.systemPackages = with pkgs; [
    fstl
    gnome-font-viewer
    imhex
    meshlab
    sqlitebrowser
    tabiew
    tabiewDesktop
    video-trimmer
  ];

  xdg.mime.defaultApplications =
    assoc "thunar.desktop" [ "inode/directory" ]
    // assoc "firefox.desktop" [
      "text/html"
      "x-scheme-handler/http"
      "x-scheme-handler/https"
    ]
    // assoc "org.pwmt.zathura.desktop" [
      "application/pdf"
      "application/epub+zip"
      "application/oxps"
      "application/postscript"
      "application/vnd.comicbook+zip"
      "application/vnd.comicbook-rar"
      "application/x-cb7"
      "application/x-cbt"
      "application/x-fictionbook+xml"
      "application/x-mobipocket-ebook"
      "image/vnd.djvu"
      "image/vnd.djvu+multipage"
    ]
    // assoc "nvim.desktop" [
      "text/plain"
      "text/markdown"
      "text/x-shellscript"
      "text/x-python"
      "text/x-csrc"
      "text/x-chdr"
      "text/x-c++src"
      "text/rust"
      "text/x-nix"
      "text/x-lua"
      "application/json"
      "application/toml"
      "application/x-yaml"
      "application/xml"
      "application/x-shellscript"
      "application/yaml"
      "application/javascript"
      "application/sql"
      "application/x-desktop"
      "application/x-php"
      "application/x-perl"
      "application/x-ruby"
      "application/x-zerosize"
      "text/css"
      "text/javascript"
      "text/vnd.trolltech.linguist" # .ts
      "text/x-c++hdr"
      "text/x-cmake"
      "text/x-go"
      "text/x-java"
      "text/x-log"
      "text/x-makefile"
      "text/x-patch"
      "text/x-python3"
      "text/x-tex"
      "text/vnd.typst"
      "application/x-tiled-tsx" # .tsx
      "application/x-ipynb+json"
    ]
    // assoc "tabiew.desktop" tableTypes
    // assoc "sqlitebrowser.desktop" [
      "application/vnd.sqlite3"
      "application/x-sqlite3"
      "application/geopackage+sqlite3"
    ]
    // assoc "fstlapp-fstl.desktop" [ "model/stl" ]
    // assoc "meshlab.desktop" [
      "model/3mf"
      "model/gltf+json"
      "model/gltf-binary"
      "model/obj"
      "model/vnd.collada+xml"
      "model/x-ply"
    ]
    // assoc "org.gnome.font-viewer.desktop" [
      "font/collection"
      "font/otf"
      "font/ttf"
      "font/woff"
      "font/woff2"
    ]
    // assoc "imhex.desktop" [
      "application/octet-stream"
      "application/x-java"
      "application/x-object"
      "application/x-sharedlib"
    ]
    // assoc "gnome-disk-image-mounter.desktop" [
      "application/vnd.efi.img"
      "application/vnd.efi.iso"
      "application/x-cd-image"
      "application/x-raw-disk-image"
    ]
    // assoc "org.gnome.FileRoller.desktop" [
      "application/zip"
      "application/x-tar"
      "application/gzip"
      "application/x-compressed-tar"
      "application/x-bzip2-compressed-tar"
      "application/x-xz-compressed-tar"
      "application/x-zstd-compressed-tar"
      "application/zstd"
      "application/x-7z-compressed"
      "application/vnd.rar"
      "application/x-rar"
      "application/bzip2"
      "application/java-archive"
      "application/vnd.android.package-archive"
      "application/vnd.debian.binary-package"
      "application/vnd.ms-cab-compressed"
      "application/x-bzip"
      "application/x-bzip2"
      "application/x-bzip-compressed-tar"
      "application/x-cpio"
      "application/x-java-archive"
      "application/x-lz4"
      "application/x-lzma"
      "application/x-rpm"
      "application/x-xz"
    ]
    // lib.optionalAttrs config.apps.media.enable (
      assoc "swayimg.desktop" [
        "image/png"
        "image/jpeg"
        "image/gif"
        "image/webp"
        "image/avif"
        "image/heic"
        "image/heif"
        "image/jxl"
        "image/bmp"
        "image/tiff"
        "image/svg+xml"
        "image/x-icon"
        "image/vnd.microsoft.icon"
        "image/x-exr"
        "image/x-portable-anymap"
        "image/x-portable-bitmap"
        "image/x-portable-graymap"
        "image/x-portable-pixmap"
        "image/x-tga"
      ]
      // assoc "mpv.desktop" [
        "video/mp4"
        "video/x-matroska"
        "video/matroska"
        "video/webm"
        "video/quicktime"
        "video/x-msvideo"
        "video/mpeg"
        "audio/mpeg"
        "audio/flac"
        "audio/ogg"
        "audio/opus"
        "audio/wav"
        "audio/x-wav"
        "audio/aac"
        "audio/mp4"
        "application/ogg"
        "audio/aiff"
        "audio/x-aiff"
        "audio/vnd.wave"
        "audio/webm"
        "audio/x-m4a"
        "audio/x-matroska"
        "audio/x-mpegurl"
        "audio/x-ms-wma"
        "audio/x-opus+ogg"
        "audio/x-vorbis+ogg"
        "video/3gpp"
        "video/mp2t"
        "video/ogg"
        "video/vnd.avi"
        "video/x-flv"
        "video/x-m4v"
        "video/x-ms-wmv"
        "video/x-theora+ogg"
      ]
    );
}

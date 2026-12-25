{ lib, unwrapped }:
let
  # Compilers, linters, bundlers and installers that the built app never loads.
  buildOnly = [
    "@effect+tsgo"
    "@electron+rebuild"
    "@esbuild+"
    "@oxfmt+"
    "@oxlint"
    "@react-native+"
    "@rolldown+"
    "@types+"
    "@voidzero-dev+"
    "app-builder"
    "electron-builder"
    "electron-winstaller"
    "esbuild@"
    "hermes-"
    "lightningcss"
    "lucide"
    "prettier@"
    "react-devtools-core"
    "react-native"
    "typescript@"
    "vite-plus"
  ];
in
unwrapped.overrideAttrs (old: {
  preInstall = (old.preInstall or "") + ''
    rm -rf ${lib.concatMapStringsSep " " (p: "node_modules/.pnpm/${p}*") buildOnly}
    find apps -name '*.map' -delete
  '';
})

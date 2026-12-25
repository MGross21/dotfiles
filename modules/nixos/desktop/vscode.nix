{
  config,
  inputs,
  lib,
  pkgs,
  ...
}:
let
  inherit (config) dev;
  marketplace =
    inputs.nix-vscode-extensions.extensions.${pkgs.stdenv.hostPlatform.system}.vscode-marketplace;
in
lib.mkIf config.apps.enable {
  home-manager.sharedModules = [
    (
      { config, lib, ... }:
      {
        programs.vscode = {
          enable = true;
          mutableExtensionsDir = false;

          profiles.default = {
            enableUpdateCheck = false;
            enableExtensionUpdateCheck = false;
            mutableUserSettings = true;

            extensions =
              with pkgs.vscode-extensions;
              [
                # Agents
                anthropic.claude-code
                marketplace.openai.chatgpt

                # Git and remote
                github.vscode-github-actions
                github.vscode-pull-request-github
                mhutchie.git-graph
                ms-azuretools.vscode-containers
                ms-vscode-remote.remote-containers
                ms-vscode-remote.remote-ssh
                ms-vscode-remote.remote-ssh-edit

                # Nix, C++ and QML
                bbenoist.nix
                mkhl.direnv
                ms-vscode.cmake-tools
                ms-vscode.cpptools
                marketplace.theqtcompany.qt-core
                marketplace.theqtcompany.qt-qml

                # Data and prose
                bierner.markdown-mermaid
                davidanson.vscode-markdownlint
                mechatroner.rainbow-csv
                redhat.vscode-xml
                redhat.vscode-yaml
                tamasfe.even-better-toml
                tomoki1207.pdf
                yzhang.markdown-all-in-one

                # Icons
                antfu.icons-carbon
                pkief.material-icon-theme
              ]
              ++ lib.optionals dev.rust.enable [
                rust-lang.rust-analyzer
                vadimcn.vscode-lldb
              ]
              ++ lib.optionals dev.python.enable [
                charliermarsh.ruff
                ms-python.debugpy
                ms-python.python
                ms-python.vscode-pylance
                ms-toolsai.jupyter
                ms-toolsai.jupyter-keymap
                ms-toolsai.jupyter-renderers
              ]
              ++ lib.optionals dev.js.enable [
                esbenp.prettier-vscode
                marketplace.expo.vscode-expo-tools
              ]
              ++ lib.optionals dev.jvm.enable [
                redhat.java
                vscjava.vscode-gradle
                vscjava.vscode-java-debug
                vscjava.vscode-java-test
                mathiasfrohlich.kotlin
              ];
          };
        };

        # VS Code rewrites argv.json in place, so it cannot be a store symlink.
        home.activation.vscodeArgvJson = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
          run install -Dm600 ${
            (pkgs.formats.json { }).generate "vscode-argv.json" {
              enable-crash-reporter = false;
              password-store = "gnome-libsecret";
            }
          } "${config.home.homeDirectory}/.vscode/argv.json"
        '';
      }
    )
  ];
}

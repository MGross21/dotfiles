{
  config,
  inputs,
  lib,
  pkgs,
  ...
}:
let
  inherit (config) dev theming;
  marketplace =
    inputs.nix-vscode-extensions.extensions.${pkgs.stdenv.hostPlatform.system}.vscode-marketplace;

  iconColor = theming.colors.fg;
  iconSaturation = 0;

  # The extension applies its settings by rewriting its own files, which the store forbids.
  materialIconTheme = pkgs.vscode-extensions.pkief.material-icon-theme.overrideAttrs (old: {
    nativeBuildInputs = old.nativeBuildInputs ++ [ pkgs.jq ];
    postInstall = (old.postInstall or "") + ''
      pushd "$out/$installPrefix"
      for icon in file folder folder-open folder-root folder-root-open; do
        substituteInPlace "icons/$icon.svg" --replace-fail "#90a4ae" "${iconColor}"
      done
      sed -i -E '0,/<svg /s//<svg filter="url(#saturation)" /; s|</svg>|<filter id="saturation"><feColorMatrix type="saturate" values="${toString iconSaturation}"/></filter></svg>|' icons/*.svg
      jq '.hidesExplorerArrows = true' dist/material-icons.json > manifest.json
      mv manifest.json dist/material-icons.json
      popd
    '';
  });

  # Activation fails when it cannot create this directory.
  debugpy = pkgs.vscode-extensions.ms-python.debugpy.overrideAttrs (old: {
    postInstall = (old.postInstall or "") + ''
      mkdir "$out/$installPrefix/.noConfigDebugAdapterEndpoints"
    '';
  });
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

            userSettings = {
              "material-icon-theme.files.color" = iconColor;
              "material-icon-theme.folders.color" = iconColor;
              "material-icon-theme.rootFolders.color" = iconColor;
              "material-icon-theme.saturation" = iconSaturation;
              "material-icon-theme.hidesExplorerArrows" = true;
              "workbench.iconTheme" = "material-icon-theme";
              "workbench.productIconTheme" = "icons-carbon";
              "workbench.editor.showIcons" = false;
              "workbench.layoutControl.enabled" = false;
              "workbench.navigationControl.enabled" = false;
              "workbench.sideBar.location" = "right";
              "workbench.startupEditor" = "none";
              "window.commandCenter" = false;
              "window.menuBarVisibility" = "toggle";
              "git-graph.tabIconColourTheme" = "grey";

              "editor.fontFamily" = "'${theming.fonts.monospace.name}', monospace";
              "editor.minimap.enabled" = false;
              "editor.tabCompletion" = "on";
              "diffEditor.ignoreTrimWhitespace" = true;
              "files.autoSave" = "afterDelay";
              "terminal.integrated.enableImages" = true;
              "terminal.integrated.initialHint" = false;

              "explorer.confirmDelete" = false;
              "explorer.confirmDragAndDrop" = false;
              "explorer.confirmPasteNative" = false;
              "git.autofetch" = true;
              "git.confirmSync" = false;
              "git.replaceTagsWhenPull" = true;

              "telemetry.telemetryLevel" = "off";
              "telemetry.editStats.enabled" = false;
              "telemetry.feedback.enabled" = false;

              "editor.defaultFormatter" = null;
              "notebook.defaultFormatter" = if dev.python.enable then "charliermarsh.ruff" else null;
              "[kotlin]"."editor.defaultFormatter" = null;
              "[nix]"."editor.defaultFormatter" = "jnoortheen.nix-ide";

              "nix.enableLanguageServer" = true;
              "nix.serverPath" = lib.getExe pkgs.nixd;
              "nix.serverSettings".nixd.formatting.command = [ (lib.getExe pkgs.nixfmt) ];

              "qt-qml.qmlls.customExePath" = lib.getExe' pkgs.qt6.qtdeclarative "qmlls";
            }
            // lib.optionalAttrs dev.python.enable {
              "[python]"."editor.defaultFormatter" = "charliermarsh.ruff";
              "python.analysis.addHoverSummaries" = true;
              "python.analysis.typeCheckingMode" = "standard";
            }
            // lib.optionalAttrs dev.rust.enable {
              "rust-analyzer.assist.preferSelf" = true;
              "rust-analyzer.completion.fullFunctionSignatures.enable" = true;
              "rust-analyzer.completion.hideDeprecated" = true;
              "rust-analyzer.completion.termSearch.enable" = true;
              "rust-analyzer.diagnostics.styleLints.enable" = true;
              "rust-analyzer.gotoImplementations.filterAdjacentDerives" = true;
            }
            // lib.optionalAttrs dev.js.enable (
              lib.genAttrs
                [
                  "[css]"
                  "[html]"
                  "[javascript]"
                  "[javascriptreact]"
                  "[json]"
                  "[jsonc]"
                  "[typescript]"
                  "[typescriptreact]"
                ]
                (_: {
                  "editor.defaultFormatter" = "esbenp.prettier-vscode";
                })
            );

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
                ms-vscode.remote-explorer

                # Nix, C++ and QML
                jnoortheen.nix-ide
                mkhl.direnv
                ms-vscode.cmake-tools
                ms-vscode.cpptools
                ms-vscode.makefile-tools
                marketplace.theqtcompany.qt-core
                marketplace.theqtcompany.qt-qml

                # Syntax and paths
                christian-kohler.path-intellisense
                drblury.protobuf-vsc
                mathiasfrohlich.kotlin

                # Data and prose
                bierner.markdown-preview-github-styles
                marketplace.bierner.markdown-yaml-preamble
                davidanson.vscode-markdownlint
                mechatroner.rainbow-csv
                redhat.vscode-xml
                redhat.vscode-yaml
                marketplace.slevesque.vscode-3dviewer
                tamasfe.even-better-toml
                tomoki1207.pdf
                yzhang.markdown-all-in-one

                # Icons
                antfu.icons-carbon
                materialIconTheme
              ]
              ++ lib.optionals dev.rust.enable [
                rust-lang.rust-analyzer
                vadimcn.vscode-lldb
              ]
              ++ lib.optionals dev.python.enable [
                charliermarsh.ruff
                debugpy
                ms-python.python
                ms-python.vscode-pylance
                ms-toolsai.jupyter
                ms-toolsai.jupyter-keymap
                ms-toolsai.jupyter-renderers
                ms-toolsai.vscode-jupyter-cell-tags
                ms-toolsai.vscode-jupyter-slideshow
              ]
              ++ lib.optionals dev.js.enable [
                christian-kohler.npm-intellisense
                dbaeumer.vscode-eslint
                denoland.vscode-deno
                ecmel.vscode-html-css
                esbenp.prettier-vscode
                oxc.oxc-vscode
                marketplace.expo.vscode-expo-tools
              ]
              ++ lib.optionals dev.jvm.enable [
                redhat.java
                vscjava.vscode-gradle
                vscjava.vscode-java-debug
                vscjava.vscode-java-dependency
                vscjava.vscode-java-test
                vscjava.vscode-maven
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

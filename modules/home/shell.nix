{
  config,
  lib,
  pkgs,
  ...
}:
let
  c = config.theming.colors;
  inherit (config.theming) accent;
  fdExcludes = "--follow --exclude node_modules --exclude __pycache__ --exclude .venv";
  homeHash = lib.head (lib.splitString "-" (baseNameOf config.home.path));

  zstyle =
    ctx: style: value:
    "zstyle ${lib.escapeShellArg ctx} ${style} ${lib.escapeShellArgs (lib.toList value)}";
  completionStyles = {
    ":completion:*" = {
      menu = "no"; # fzf-tab draws the menu
      matcher-list = [
        "m:{a-zA-Z}={A-Za-z}"
        "r:|?=**"
        "l:|=* r:|=*"
      ];
      list-colors = "";
      group-name = "";
      use-cache = "on";
      cache-path = "${config.xdg.cacheHome}/zsh";
    };
    ":completion:*:descriptions".format = "[%d]";
    ":fzf-tab:*" = {
      use-fzf-default-opts = "yes";
      switch-group = [
        "<"
        ">"
      ];
    };
    ":fzf-tab:complete:(cd|__zoxide_z):*".fzf-preview =
      "eza --tree --level=1 --color=always --icons=always $realpath";
    ":completion:*:*:kill:*".list-colors = "=(#b) #([0-9]#)*( *[a-z])*=34=31=33";
  };
  zstyles = lib.concatLines (
    lib.concatLists (lib.mapAttrsToList (ctx: lib.mapAttrsToList (zstyle ctx)) completionStyles)
  );
in
{
  home.sessionVariables = {
    EDITOR = "nvim";
    PAGER = "less";
    LESS = "-R -i -w -M -z-4";
    CLICOLOR = "1";
    VIRTUAL_ENV_DISABLE_PROMPT = "1";
    COLORTERM = "truecolor";
    CLAUDE_CODE_SHELL = lib.getExe pkgs.bashInteractive;
  };

  # Also writes ~/.profile, which the graphical session sources for these variables.
  programs.bash.enable = true;

  programs.starship = {
    enable = true;
    settings = {
      add_newline = false;
      palette = "theme";
      palettes.theme.accent = accent;
      format = "$directory$git_branch$git_state$git_status$cmd_duration$jobs$line_break$nix_shell$python$character";
      directory = {
        style = "blue";
        truncation_length = 3;
      };
      git_branch = {
        format = "[$branch]($style)";
        style = "bright-black";
      };
      git_state = {
        format = " \\([$state( $progress_current/$progress_total)]($style)\\)";
        style = "bright-black";
      };
      # Zero-width symbols collapse every change type into a single "*".
      git_status = {
        format = "[[(*$conflicted$untracked$modified$staged$renamed$deleted)](accent)( $ahead_behind$stashed)]($style) ";
        style = "cyan";
        conflicted = "​";
        untracked = "​";
        modified = "​";
        staged = "​";
        renamed = "​";
        deleted = "​";
        stashed = "≡";
      };
      cmd_duration = {
        format = "[$duration]($style) ";
        style = "yellow";
      };
      jobs = {
        format = "[$symbol$number]($style) ";
        symbol = "✦";
        style = "bright-black";
      };
      nix_shell = {
        format = "[❄ $name]($style) ";
        style = "blue";
      };
      python = {
        format = "[$virtualenv]($style) ";
        style = "bright-black";
        detect_extensions = [ ];
        detect_files = [ ];
        detect_folders = [ ];
      };
      character = {
        success_symbol = "[❯](accent)";
        error_symbol = "[❯](red)";
        vimcmd_symbol = "[❮](green)";
      };
    };
  };

  programs.fzf = {
    enable = true;
    defaultCommand = "fd --type f ${fdExcludes}";
    defaultOptions = [
      "--height=~80%"
      "--layout=reverse"
      "--border"
      "--color=fg:-1,bg:-1,hl:4"
      "--color=fg+:7,bg+:0,hl+:5"
      "--color=info:4,prompt:1,pointer:2,marker:3,spinner:6,header:8"
    ];
    fileWidget = {
      command = "fd ${fdExcludes}";
      options = [
        "--preview 'bat --style=numbers --color=always --line-range :100 {}'"
        "--bind 'ctrl-/:toggle-preview'"
      ];
    };
    changeDirWidget = {
      command = "fd --type d ${fdExcludes}";
      options = [
        "--preview 'eza --tree --level=2 --color=always --icons=always {} | head -50'"
      ];
    };
    historyWidget.command = "";
  };

  programs.btop = {
    enable = true;
    settings = {
      color_theme = "TTY";
      theme_background = false;
    };
  };

  programs.eza = {
    enable = true;
    icons = "auto";
    colors = "auto";
  };

  programs.bat = {
    enable = true;
    config = {
      theme = "ansi";
      style = "plain";
    };
  };

  programs.fd = {
    enable = true;
    hidden = true;
    ignores = [ ".git/" ];
  };

  programs.ripgrep = {
    enable = true;
    arguments = [
      "--smart-case"
      "--hidden"
      "--glob=!.git/"
    ];
  };

  programs.direnv = {
    enable = true;
    silent = true;
    nix-direnv.enable = true;
  };

  programs.atuin = {
    enable = true;
    flags = [ "--disable-up-arrow" ];
    settings = {
      update_check = false;
      style = "compact";
    };
  };

  programs.tealdeer = {
    enable = true;
    settings.updates.auto_update = true;
  };

  programs.zoxide = {
    enable = true;
    options = [
      "--cmd"
      "cd"
    ];
  };

  programs.zsh = {
    enable = true;
    defaultKeymap = "emacs";

    enableCompletion = true;
    # Dump is keyed on the user and system profiles so it regenerates after a switch.
    completionInit = ''
      () {
        local dir=$HOME/.cache/zsh/completions uvx=''${commands[uvx]:A}
        [[ -n $uvx ]] || return
        [[ -r $dir/.uvx && "$(<$dir/.uvx)" == "$uvx" ]] ||
          { mkdir -p $dir && uvx --generate-shell-completion zsh >| $dir/_uvx && print -r -- $uvx >| $dir/.uvx }
        fpath=($dir $fpath)
      }
      autoload -Uz compinit
      _zcompdump=$HOME/.cache/zsh/zcompdump-${homeHash}-''${''${''${:-/run/current-system}:A:t}%%-*}
      if [[ -f $_zcompdump ]]; then
        compinit -C -d $_zcompdump
      else
        mkdir -p ''${_zcompdump:h}
        rm -f ''${_zcompdump:h}/zcompdump-*(N)
        compinit -d $_zcompdump
      fi
      unset _zcompdump
    '';

    plugins = [
      {
        name = "fzf-tab";
        src = pkgs.zsh-fzf-tab;
        file = "share/fzf-tab/fzf-tab.plugin.zsh";
      }
    ];

    autosuggestion = {
      enable = true;
      highlight = "fg=8";
      strategy = [
        "history"
        "completion"
        "match_prev_cmd"
      ];
    };

    syntaxHighlighting = {
      enable = true;
      highlighters = [
        "brackets"
        "pattern"
        "cursor"
        "regexp"
        "root"
        "line"
      ];
      styles =
        let
          fgAccent = "fg=${accent}";
          quoted = "fg=${c.brightYellow}";
        in
        {
          command = fgAccent;
          builtin = fgAccent;
          alias = fgAccent;
          suffix-alias = fgAccent;
          function = fgAccent;
          precommand = "${fgAccent},underline";
          reserved-word = "fg=${c.blue}";
          single-quoted-argument = quoted;
          double-quoted-argument = quoted;
          dollar-quoted-argument = quoted;
          globbing = "fg=${c.magenta}";
          history-expansion = "fg=${c.magenta}";
          comment = "fg=${c.brightBlack}";
          bracket-level-1 = "${fgAccent},bold";
          bracket-level-2 = "fg=${c.blue},bold";
          bracket-level-3 = "fg=${c.magenta},bold";
          bracket-level-4 = "${quoted},bold";
        };
    };

    historySubstringSearch = {
      enable = true;
      searchUpKey = [
        "^[[A"
        "^P"
      ];
      searchDownKey = [
        "^[[B"
        "^N"
      ];
    };

    shellAliases = lib.genAttrs [
      "nix"
      "nh"
      "home-manager"
      (if pkgs.stdenv.hostPlatform.isDarwin then "darwin-rebuild" else "nixos-rebuild")
    ] (cmd: "noglob ${cmd}");

    history = {
      path = "$HOME/.zsh_history";
      size = 50000;
      save = 50000;
      ignoreAllDups = true;
      ignoreSpace = true;
      share = true;
    };

    setOptions = [
      "HIST_REDUCE_BLANKS"
      "INC_APPEND_HISTORY"
      "HIST_VERIFY"
      "AUTO_CD"
      "AUTO_PUSHD"
      "PUSHD_IGNORE_DUPS"
      "PUSHD_SILENT"
      "EXTENDED_GLOB"
      "GLOB_DOTS"
      "NO_NOMATCH"
      "PROMPT_SUBST"
      "INTERACTIVE_COMMENTS"
      "NO_CLOBBER"
      "IGNORE_EOF"
      "CORRECT"
      "NO_BEEP"
      "MULTIOS"
      "NOTIFY"
    ];

    localVariables = {
      CORRECT_IGNORE = [
        "_*"
        ".*"
      ];
      HISTORY_SUBSTRING_SEARCH_HIGHLIGHT_FOUND = "bg=${accent},fg=${c.bg},bold";
      HISTORY_SUBSTRING_SEARCH_HIGHLIGHT_NOT_FOUND = "bg=${c.red},fg=${c.bg},bold";
    };

    siteFunctions = {
      sshe = builtins.readFile ./sshe.zsh;
    };

    initContent = ''
      [[ $TERM == dumb ]] && unsetopt zle && PS1='$ '

      ${zstyles}
    '';
  };
}

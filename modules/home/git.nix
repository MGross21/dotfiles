{ config, ... }:
let
  c = config.theming.colors;
  inherit (config.theming) accent;
in
{
  programs.gh.enable = true;

  programs.delta = {
    enable = true;
    enableGitIntegration = true;
    options = {
      navigate = true;
      syntax-theme = "ansi";
    };
  };

  programs.difftastic.enable = true;

  programs.lazygit = {
    enable = true;
    settings = {
      git.pagers = [ { pager = "delta --paging=never"; } ];
      gui.theme = {
        activeBorderColor = [
          accent
          "bold"
        ];
        inactiveBorderColor = [ c.brightBlack ];
        searchingActiveBorderColor = [
          c.yellow
          "bold"
        ];
        optionsTextColor = [ c.blue ];
        selectedLineBgColor = [ c.selection ];
        cherryPickedCommitBgColor = [ c.selection ];
        cherryPickedCommitFgColor = [ accent ];
        unstagedChangesColor = [ c.red ];
        defaultFgColor = [ c.fg ];
      };
    };
  };

  programs.git = {
    enable = true;
    settings = {
      init.defaultBranch = "main";
      alias.dft = "-c diff.external=difft diff";

      user = {
        name = config.user.fullName;
        inherit (config.user) email;
      };

      core = {
        editor = "nvim";
        autocrlf = "input";
      };

      fetch.prune = true;
      pull.ff = "only";
      push.autoSetupRemote = true;
      rebase.autoStash = true;
    };
  };
}

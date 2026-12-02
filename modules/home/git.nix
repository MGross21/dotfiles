{ config, ... }:
{
  programs.gh.enable = true;

  programs.delta = {
    enable = true;
    enableGitIntegration = true;
    options.navigate = true;
  };

  programs.lazygit = {
    enable = true;
    settings.git.pagers = [ { pager = "delta --paging=never"; } ];
  };

  programs.git = {
    enable = true;
    settings = {
      init.defaultBranch = "main";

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

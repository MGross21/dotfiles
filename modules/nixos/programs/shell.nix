{ pkgs, ... }:
{
  programs.zsh.enableLsColors = false;

  users.defaultUserShell = pkgs.zsh;
}

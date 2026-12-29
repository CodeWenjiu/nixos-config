{
  pkgs,
  ...
}:
{
  home.packages = [ pkgs.wev ];

  programs.nushell.shellAliases = {
    sys_keyscan = "wev";
  };
}

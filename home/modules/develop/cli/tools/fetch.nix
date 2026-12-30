{
  pkgs,
  ...
}:
{
  home.packages = with pkgs; [
    onefetch
    bottom
    # btop
    nvtop
  ];

  programs.nushell.shellAliases = {
    gitfetch = "onefetch";
    systop = "btm";
    gputop = "nvtop";
  };
}

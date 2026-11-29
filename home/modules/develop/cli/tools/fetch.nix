{
  pkgs,
  ...
}:
{
  home.packages = with pkgs; [
    onefetch
    bottom
    # btop
  ];

  programs.nushell.shellAliases = {
    gitfetch = "onefetch";
    systop = "btm";
    # 命令名跨平台，具体装哪个 nvtop 变体（intel/amd/nvidia/full）由平台层决定，
    # 见 home/platform/x86/intel.nix。
    gputop = "nvtop";
  };
}

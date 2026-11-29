{
  pkgs,
  ...
}:
let
  # nvtop 的 full 变体一次覆盖 AMD/Intel/NVIDIA/Apple/Adreno/Mali/V3D 等
  # 后端，换架构或显卡都不用改这里；cudaSupport 默认关闭，不会拖进 CUDA。
  gputop = pkgs.nvtopPackages.full;
in
{
  home.packages = with pkgs; [
    onefetch
    bottom
    # btop
    gputop
  ];

  programs.nushell.shellAliases = {
    gitfetch = "onefetch";
    systop = "btm";
    gputop = "nvtop";
  };
}

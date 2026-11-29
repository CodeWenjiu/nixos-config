# 用户层：Intel 平台的会话变量与工具。
# 系统侧对应 platform/x86/intel.nix（GPU 驱动包、32 位驱动），两边要成对出现。
{ pkgs, ... }:
{
  home.packages = [
    pkgs.intel-gpu-tools # intel_gpu_top：按引擎看 Intel GPU
    # 界面与 `gputop` 别名在 home/modules/develop/cli/tools/fetch.nix；
    # 这里只选 nvtop 的后端变体，避免把 NVIDIA/AMD 的库拉进闭包。
    pkgs.nvtopPackages.intel
  ];

  home.sessionVariables = {
    # Intel Arc / Xe 媒体栈
    INTEL_MEDIA_RUNTIME = "ONEVPL";
    LIBVA_DRIVER_NAME = "iHD"; # intel-media-driver
    VDPAU_DRIVER = "va_gl"; # libvdpau-va-gl

    # 只暴露 Intel 的 Vulkan ICD。路径由系统图形栈（hardware.graphics）
    # 提供，文件名带架构后缀。
    VK_ICD_FILENAMES = "/run/opengl-driver/share/vulkan/icd.d/intel_icd.x86_64.json";
  };
}

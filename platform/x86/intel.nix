# 平台层：vendor 维度。Intel 平台的系统配置，隐含 x86_64（由宿主 import
# platform/x86/main.nix 保证）。
#
# 用户侧的会话变量（LIBVA_DRIVER_NAME / VK_ICD_FILENAMES 等）在
# home/platform/x86/intel.nix，两边要成对出现。
{ lib, pkgs, ... }:
{
  # Thunderbolt / USB4 设备授权。
  services.hardware.bolt.enable = true;

  # Intel GPU：VA-API 硬解、VDPAU 桥接、OpenCL。
  hardware.graphics.extraPackages = with pkgs; [
    intel-media-driver # LIBVA_DRIVER_NAME=iHD
    intel-vaapi-driver # LIBVA_DRIVER_NAME=i965（老应用偶尔要用）
    libvdpau-va-gl
    intel-compute-runtime # OpenCL
  ];

  # 32 位驱动只在 x86_64 上有构建。
  hardware.graphics.extraPackages32 = lib.optionals pkgs.stdenv.hostPlatform.isx86_64 (
    with pkgs.pkgsi686Linux; [
      intel-media-driver
      intel-vaapi-driver
      libvdpau-va-gl
    ]
  );

  environment.systemPackages = with pkgs; [
    bolt
  ];
}

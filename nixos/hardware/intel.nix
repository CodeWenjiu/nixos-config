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

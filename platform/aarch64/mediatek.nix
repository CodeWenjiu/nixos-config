# MediaTek 平台层（当前目标：MT6895 / xaga）。
#
# 内核来自 MT6895-Mainline 的 7.3 分支，带 xaga 的 DTS 和一堆 downstream
# 驱动；rootfs 初期继续用移植仓库的 initramfs，而不是 NixOS stage-1：
# 它负责挂载 userdata (/dev/sdc86)、清理 expdb、从 nvdata 复制 WiFi/BT
# NVRAM 和 firmware，并提供音量键 ADB/init2nd 恢复模式。
{ pkgs, ... }:
{
  boot.kernelPackages = pkgs.linuxPackagesFor (
    pkgs.callPackage ./mediatek/linux-mt6895.nix { }
  );

  # boot.img 使用移植仓库的 external initramfs（见 hosts/xaga/default.nix），
  # 不生成 NixOS stage-1。
  boot.initrd.enable = false;
}

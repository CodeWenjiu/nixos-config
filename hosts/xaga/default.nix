# 小米 Redmi Note 11T Pro / POCO X4 GT / Redmi K50i（xaga, MT6895）
# 主线 Linux 移植目标。
#
# 启动链与普通 NixOS 主机不同，NixOS 的 bootloader 模块不参与：
#   fastboot flash lk lk.img        # 必须是与内核配套的 LK
#   fastboot flash boot boot.img    # Image + 内嵌 DTB + initramfs
#   fastboot flash userdata rootfs  # 会清空 Android 用户数据
#
# 根文件系统在 userdata（主线内核对它的命名是 /dev/sdc86），
# WiFi 配置在首次启动时从 nvdata（/dev/sdc13）复制。
{ ... }:
{
  imports = [
    ../../platform/aarch64/main.nix
    ../../platform/aarch64/mediatek.nix
  ];

  networking.hostName = "xaga";
  time.timeZone = "Asia/Shanghai";
  system.stateVersion = "26.11";

  # 占位：实际 rootfs 会格式化成 ext4 后刷到 userdata。
  fileSystems."/" = {
    device = "/dev/sdc86";
    fsType = "ext4";
  };

  # 启动由外部 boot.img + 配套 LK 负责。
  boot.loader.grub.enable = false;

  # TODO(xaga): 内核/DTB/initramfs 与 firmware 落地后在这里接
  # MT6895-Mainline 的 kernelPackage，并补上 nvdata/firmware 挂载。
}

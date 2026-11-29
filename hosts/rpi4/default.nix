# 树莓派 4 占位主机。
# 现在只用来验证 flake 能为 aarch64 主机求值；真正上机时再接
# hardware-configuration.nix 和拆好的共享层（configuration.nix 里仍有 x86 假设）。
{ ... }:
{
  networking.hostName = "rpi4";
  time.timeZone = "Asia/Shanghai";
  system.stateVersion = "26.11";

  # 占位：上机时由 nixos-generate-config 生成的 hardware-configuration.nix 替换。
  fileSystems."/" = {
    device = "/dev/disk/by-label/NIXOS_SD";
    fsType = "ext4";
  };

  # RPi4 走 extlinux（UEFI 固件下也可换 systemd-boot），不需要 GRUB。
  boot.loader.grub.enable = false;
  boot.loader.generic-extlinux-compatible.enable = true;
}

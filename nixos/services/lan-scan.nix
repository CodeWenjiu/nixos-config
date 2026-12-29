# 局域网设备发现，替代 whosthere：它的 TUI 在这台机器上一启动就无声挂住
# （连 `scan` 子命令都要手动 `-i wlp0s20f3` 才有结果），没有可用的交互界面。
#
# 这里只留 Home Manager 做不到的两件事：
# - arp-scan 需要 raw socket，`programs.arp-scan` 生成的是 /run/wrappers 下带
#   cap_net_raw 的 setcap 包装器，setcap 必须 root；
# - avahi 是系统服务，且 nssmdns4 会改 /etc/nsswitch.conf（系统文件）。
# 用户侧的 `avahi-browse` 放在 home/modules/media/main.nix。
{ ... }:
{
  programs.arp-scan.enable = true;

  services.avahi = {
    enable = true;
    nssmdns4 = true;
  };
}

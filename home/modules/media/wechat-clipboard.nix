{ pkgs, lib, ... }:
{
  systemd.user.services.wechat-clipboard = {
    Unit = {
      Description = "Fix mislabeled WeChat clipboard images";
      PartOf = [ "graphical-session.target" ];
    };
    Service = {
      Environment = "PATH=${lib.makeBinPath [ pkgs.coreutils pkgs.wl-clipboard pkgs.ffmpeg ]}";
      ExecStart = "${pkgs.wl-clipboard}/bin/wl-paste -n -t text/uri-list --watch ${pkgs.nushell}/bin/nu --no-config-file --stdin ${./wechat-clipboard.nu}";
      Restart = "on-failure";
    };
    Install.WantedBy = [ "graphical-session.target" ];
  };
}

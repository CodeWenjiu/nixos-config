{ pkgs, lib, ... }:
{
  systemd.user.services.wechat-clipboard = {
    Unit = {
      Description = "Fix mislabeled WeChat clipboard images";
      PartOf = [ "graphical-session.target" ];
    };
    Service = {
      Environment = "PATH=${lib.makeBinPath [ pkgs.wl-clipboard pkgs.ffmpeg ]}";
      ExecStart = "${pkgs.wl-clipboard}/bin/wl-paste -n -t text/uri-list --watch ${pkgs.python3}/bin/python3 ${./wechat-clipboard.py}";
      Restart = "on-failure";
    };
    Install.WantedBy = [ "graphical-session.target" ];
  };
}

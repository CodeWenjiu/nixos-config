{
  pkgs,
  ...
}:
{
  wenjiu.lazyPackages = [ "wemeet" ];

  home.packages = with pkgs; [
    wemeet
  ];

  # 共享结束后，残留的流会回退到摄像头，可能卡住整个 PipeWire 的音频连接。
  xdg.configFile."pipewire/client.conf.d/90-wemeet-screencast.conf".text = ''
    stream.rules = [
      {
        matches = [ {
          node.name = "wemeetapp"
          media.class = "Stream/Input/Video"
          media.name = "pipewire-portal-screencast"
        } ]
        actions = {
          update-props = {
            node.dont-reconnect = true
            node.dont-fallback = true
          }
        }
      }
    ]
  '';

  xdg.desktopEntries.wemeet = {
    name = "腾讯会议(Wayland)";
    genericName = "Video Conference";
    comment = "Tencent Meeting (WeMeet) for Linux (Wayland/XWayland)";
    exec = "wemeet-xwayland %U";
    icon = "wemeet";
    terminal = false;
    categories = [
      "Network"
      "VideoConference"
    ];
  };
}

{
  pkgs,
  ...
}:
{
  imports = [
    ./browser.nix
    ./chat.nix
    ./mail
    ./wechat-clipboard.nix
    ./music.nix
    ./doc.nix
    ./mime.nix
    ./video.nix
    ./obs.nix
    ./niri-zoom.nix
    ./rigili.nix
    ./horizon-launcher.nix
  ];

  home.packages = [ pkgs.ffmpeg ];
}

{
  pkgs,
  ...
}:
{
  imports = [
    ./browser.nix
    ./chat.nix
    ./wechat-clipboard.nix
    ./music.nix
    ./doc.nix
    ./mime.nix
    ./email.nix
    ./video.nix
    ./obs.nix
    ./niri-zoom.nix
    ./rigili.nix
    ./horizon-launcher.nix
  ];

  home.packages = with pkgs; [
    ffmpeg
    avahi
  ];
}

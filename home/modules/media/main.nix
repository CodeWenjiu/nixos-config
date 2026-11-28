{
  pkgs,
  ...
}:
{
  imports = [
    ./browser.nix
    ./chat.nix
    ./music.nix
    ./doc.nix
    ./mime.nix
    ./email.nix
    ./vedio.nix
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

{ pkgs, ... }:
{
  imports = [
    ./niri/main.nix
    ./noctalia/main.nix
    ./mihomo-keys.nix
  ];

  home.packages = with pkgs; [
    brightnessctl
    pamixer
    wl-clipboard
  ];
}

{ pkgs, ... }:
{
  imports = [
    ./niri/main.nix
    ./noctalia/main.nix
    ./mihomo-keys.nix
  ];

  home.packages = [ pkgs.wl-clipboard ];
}

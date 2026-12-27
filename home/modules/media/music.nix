{ pkgs, ... }:

{
  home.packages = with pkgs; [
    pwvucontrol
    localApps.cloudy
  ];
}

{
  desktopFont,
  lib,
  pkgs,
  inputs,
  ...
}:
{
  imports = [
    inputs.noctalia.homeModules.default
    ./niri.nix
  ];

  home.packages = with pkgs; [
    inputs.noctalia.packages.${pkgs.stdenv.hostPlatform.system}.default

    gpu-screen-recorder
    mpvpaper
    wf-recorder
    cava
    wlsunset

    bibata-cursors
    papirus-icon-theme

    xwayland-satellite
  ];

  # mpv-hook.lua: auto-sync video wallpaper colors to noctalia theme
  xdg.configFile."mpv/scripts/mpv-hook.lua".source = ./mpv-hook.lua;

  # Only the template is read-only; Noctalia writes the live theme for Strata.
  xdg.configFile."noctalia/templates/strata.toml".source = ./strata.toml;

  # Noctalia plugin source for the mihomo status widget. A path source keeps
  # the plugin Nix-managed and read-only for Noctalia.
  xdg.configFile."noctalia-plugins/mihomo-status".source = ./plugins/mihomo-status;

  programs.noctalia = {
    enable = true;
    systemd.enable = false;
    settings = lib.recursiveUpdate (builtins.fromTOML (builtins.readFile ./config.toml)) {
      bar.main.font_family = desktopFont;
      shell.font_family = desktopFont;
    };
  };
}

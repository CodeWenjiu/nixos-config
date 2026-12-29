{
  config,
  desktopFont,
  lib,
  pkgs,
  inputs,
  ...
}:
{
  imports = [
    inputs.noctalia.homeModules.default
  ];

  home.packages = with pkgs; [
    gpu-screen-recorder
    mpvpaper
    wf-recorder
    cava
    wlsunset

    bibata-cursors
    papirus-icon-theme
  ];

  # mpv-hook.lua: auto-sync video wallpaper colors to noctalia theme
  xdg.configFile."mpv/scripts/mpv-hook.lua".source = ./mpv-hook.lua;

  # Noctalia renders writable themes from the read-only templates.
  xdg.configFile."noctalia/templates/strata.toml".source = ./strata.toml;
  xdg.configFile."noctalia/templates/winc.json".source = ./winc.json;

  # Noctalia plugin source for the mihomo status widget. A path source keeps
  # the plugin Nix-managed and read-only for Noctalia.
  xdg.configFile."noctalia-plugins/mihomo-status".source = ./plugins/mihomo-status;

  home.activation.noctaliaSettings = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    state="''${NOCTALIA_STATE_HOME:-${config.xdg.stateHome}}/noctalia/settings.toml"
    if [[ -f "$state" && ! -L "$state" ]]; then
      run ${lib.getExe pkgs.nushell} --no-config-file ${./managed-settings.nu} "$state" ||
        echo "Noctalia settings could not be migrated. Check $state" >&2
    fi
  '';

  programs.noctalia = {
    package = inputs.noctalia.packages.${pkgs.stdenv.hostPlatform.system}.default;
    enable = true;
    systemd.enable = false;
    settings = lib.recursiveUpdate (builtins.fromTOML (builtins.readFile ./config.toml)) {
      bar.main.font_family = desktopFont;
      shell.font_family = desktopFont;
    };
  };
}

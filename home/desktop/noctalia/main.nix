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
    mpvpaper
    wf-recorder

    bibata-cursors
    papirus-icon-theme
  ];

  # mpv-hook.lua: auto-sync video wallpaper colors to noctalia theme
  xdg.configFile."mpv/scripts/mpv-hook.lua".source = ./mpv-hook.lua;

  # Noctalia renders writable themes from the read-only templates.
  xdg.configFile."noctalia/templates/strata.toml".source = ./strata.toml;
  xdg.configFile."noctalia/templates/winc.json".source = ./winc.json;

  # Bundle the same local rules the system service injects into each profile.
  xdg.configFile."noctalia-plugins/mihomo-status".source =
    pkgs.runCommandLocal "noctalia-mihomo-status" { } ''
      mkdir "$out"
      cp ${../../../nixos/services/mihomo-rules.json} "$out/managed.json"
      cp -r ${./plugins/mihomo-status}/. "$out/"
    '';

  home.activation.noctaliaSettings = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    state="''${NOCTALIA_STATE_HOME:-${config.xdg.stateHome}}/noctalia/settings.toml"
    if [[ -f "$state" && ! -L "$state" ]]; then
      run ${lib.getExe pkgs.nushell} --no-config-file ${./managed-settings.nu} "$state" ||
        echo "Noctalia settings could not be migrated. Check $state" >&2
    fi
  '';

  # During a live switch the old Niri session may still own Noctalia's
  # per-display lock. Leave it running until the next login.
  systemd.user.services.noctalia.Service.ExecCondition =
    "${pkgs.util-linux}/bin/flock -n %t/noctalia-\${WAYLAND_DISPLAY}.lock ${pkgs.coreutils}/bin/true";

  programs.noctalia = {
    package = inputs.noctalia.packages.${pkgs.stdenv.hostPlatform.system}.default;
    enable = true;
    systemd.enable = true;
    settings = lib.recursiveUpdate (builtins.fromTOML (builtins.readFile ./config.toml)) {
      bar.main.font_family = desktopFont;
      shell.font_family = desktopFont;
    };
  };
}

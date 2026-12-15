{
  config,
  pkgs,
  lib,
  ...
}:
let
  appId = "io.github.lgse.Strata";
  settingsPath = "${config.xdg.configHome}/strata/settings.toml";
  defaultSettings = pkgs.writeText "strata-settings.toml" ''
    tenxer_mode = true
    mode = "theme"
    theme = "noctalia"
  '';
in
{
  home.packages = [ pkgs.localApps.strata ];

  # Strata rewrites its preferences; seed a writable file rather than a store symlink.
  home.activation.strataSettings = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    if [ ! -e "${settingsPath}" ] && [ ! -L "${settingsPath}" ]; then
      run install -Dm600 ${defaultSettings} "${settingsPath}"
    fi
  '';

  xdg.mimeApps.defaultApplications = {
    "inode/directory" = "${appId}.desktop";
    "x-scheme-handler/trash" = "${appId}.desktop";
  };
}

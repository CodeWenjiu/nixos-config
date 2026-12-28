{ config, pkgs, ... }:
let
  source = "${config.xdg.configHome}/zed/themes/noctalia.json";
  target = "${config.xdg.configHome}/winc/themes/noctalia-dark.json";
in
{
  systemd.user.paths.winc-theme = {
    Unit.Description = "Watch Noctalia's Zed theme";
    Path.PathChanged = source;
    Install.WantedBy = [ "paths.target" ];
  };

  # Winc 0.4.0 skips symlinks in themes/. Generate a regular file on login
  # as well as on changes, since PathChanged ignores an existing file at startup.
  systemd.user.services.winc-theme = {
    Unit = {
      Description = "Sync Noctalia Dark from Zed to Winc";
      ConditionPathExists = source;
    };
    Service = {
      Type = "oneshot";
      ExecStart = ''${pkgs.nushell}/bin/nu --no-config-file ${./winc-theme.nu} "${source}" "${target}"'';
    };
    Install.WantedBy = [ "default.target" ];
  };
}

{ config, pkgs, primaryUser, ... }:
let
  directories = pkgs.writeText "data-directories.conf" ''
    d /mnt/data 0755 ${primaryUser} users - -
    d /mnt/data/SteamLibrary 0755 ${primaryUser} users - -
    d /mnt/data/Games 0755 ${primaryUser} users - -
  '';
in
{
  # /mnt/data is optional. Never initialize the underlying root filesystem.
  systemd.services.data-directories = {
    description = "Prepare the data drive for ${primaryUser}";
    wantedBy = [ "mnt-data.mount" ];
    after = [ "mnt-data.mount" ];
    unitConfig.ConditionPathIsMountPoint = "/mnt/data";
    serviceConfig = {
      Type = "oneshot";
      ExecStart = "${config.systemd.package}/bin/systemd-tmpfiles --create ${directories}";
    };
  };
}

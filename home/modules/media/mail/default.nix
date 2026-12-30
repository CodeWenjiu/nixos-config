{ config, lib, pkgs, ... }:
let
  inherit (pkgs.localApps) carillon;
  accounts = "${config.xdg.configHome}/himalaya/config.toml";
  mailAdd = pkgs.writeShellScriptBin "mail-add" ''
    umask 077
    export PATH=${lib.makeBinPath [ pkgs.himalaya pkgs.libsecret pkgs.systemd ]}:"$PATH"
    exec ${lib.getExe pkgs.nushell} --no-config-file ${./add.nu} "$@"
  '';
in
{
  # The two clients share a private account file, outside the Nix store.
  home.packages = [ pkgs.himalaya carillon mailAdd ];
  programs.nushell.extraConfig = builtins.readFile ./inbox.nu;

  systemd.user.services.carillon = {
    Unit = {
      Description = "Notify on new mail in Himalaya inboxes";
      PartOf = [ "graphical-session.target" ];
      After = [ "graphical-session.target" ];
      ConditionFileNotEmpty = accounts;
    };
    Service = {
      RuntimeDirectory = "carillon";
      RuntimeDirectoryMode = "0700";
      UMask = "0077";
      Environment = "PATH=${lib.makeBinPath [ pkgs.libsecret ]}:${config.home.profileDirectory}/bin:/run/current-system/sw/bin";
      ExecCondition = "${lib.getExe pkgs.nushell} --no-config-file ${./watch.nu} ${accounts} %t/carillon/config.toml";
      ExecStart = "${lib.getExe carillon} watch -c %t/carillon/config.toml";
      # Carillon prints each mailbox event. Keep message details out of the journal.
      StandardOutput = "null";
      Restart = "on-failure";
      RestartSec = "30s";
    };
    Install.WantedBy = [ "graphical-session.target" ];
  };
}

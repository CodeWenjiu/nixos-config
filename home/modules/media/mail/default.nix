{ config, lib, pkgs, ... }:
let
  inherit (pkgs.localApps) carillon;
  accounts = "${config.xdg.configHome}/himalaya/config.toml";
  mailTool = name: script: pkgs.writeShellScriptBin name ''
    umask 077
    export PATH=${lib.makeBinPath [ pkgs.himalaya pkgs.libsecret pkgs.systemd ]}:"$PATH"
    exec ${lib.getExe pkgs.nushell} --no-config-file ${script} "$@"
  '';
  # Carillon exports id and flag in the hook's environment. Only forward
  # validated IMAP UIDs and known changes, never headers or message text.
  refresh = pkgs.writeShellScript "mail-refresh" ''
    if [[ $# -eq 2 ]]; then
      event=changed
      if [[ $id =~ ^[1-9][0-9]{0,9}$ ]] && (( id <= 4294967295 )); then
        case "$1:$flag" in
          add:*) event=added ;;
          flag-add:Seen) event=seen ;;
          flag-remove:Seen) event=unseen ;;
          flag-add:Flagged) event=star ;;
          flag-remove:Flagged) event=unstar ;;
        esac
      fi
      if [[ $event == changed ]]; then
        set -- changed "$2"
      else
        set -- "$event" "$2" "$id"
      fi
    else
      set -- refresh
    fi
    ${pkgs.coreutils}/bin/env -i XDG_RUNTIME_DIR="$XDG_RUNTIME_DIR" WAYLAND_DISPLAY="$WAYLAND_DISPLAY" \
      ${lib.getExe config.programs.noctalia.package} msg plugin wenjiu/mail:counts all "$@" >/dev/null 2>&1 || true
  '';
in
{
  # The two clients share a private account file, outside the Nix store.
  home.packages = [
    pkgs.himalaya
    carillon
    (mailTool "mail-add" ./add.nu)
    (mailTool "mail-panel" ./panel.nu)
    (mailTool "mail-action" ./action.nu)
  ];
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
      ExecCondition = "${lib.getExe pkgs.nushell} --no-config-file ${./watch.nu} ${accounts} %t/carillon/config.toml ${refresh}";
      ExecStart = "${lib.getExe carillon} watch -c %t/carillon/config.toml";
      ExecStartPost = refresh;
      # Carillon prints each mailbox event. Keep message details out of the journal.
      StandardOutput = "null";
      Restart = "on-failure";
      RestartSec = "30s";
    };
    Install.WantedBy = [ "graphical-session.target" ];
  };
}

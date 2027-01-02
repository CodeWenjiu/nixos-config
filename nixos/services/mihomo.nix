{
  primaryUser,
  config,
  lib,
  pkgs,
  ...
}:
# mihomo as a system service, driven by clashtui for profiles, switching and
# service restarts. The service runs as the interactive user so clashtui can
# rewrite the core config without sudo; TUN and :53 privileges come from
# systemd capabilities instead of from running as root.
#
# Local rules cannot be expressed through clashtui's override file (it replaces
# top-level keys instead of merging lists), so a small guard re-adds them
# whenever clashtui regenerates the config: boot time through ExecStartPre and
# runtime through a path unit watching the file.
let
  home = config.users.users.${primaryUser}.home;
  stateDir = "/var/lib/mihomo";
  configFile = "${stateDir}/config.yaml";
  # First start reuses whatever clashtui generated during the staging phase,
  # so a fresh machine comes up with a working subscription instead of an
  # empty direct-only config.
  stagingConfig = "${home}/.config/mihomo-tui/config.yaml";

  yq = "${pkgs.yq-go}/bin/yq";
  curl = "${pkgs.curl}/bin/curl";

  # Pass only a wake-up to the desktop. This service already runs as the
  # primary user, but it has neither the session environment nor a display.
  refreshBar = pkgs.writeShellScript "mihomo-refresh-bar" ''
    export XDG_RUNTIME_DIR="/run/user/$UID"
    [[ -S "$XDG_RUNTIME_DIR/bus" ]] || exit 0
    exec ${pkgs.systemd}/bin/systemctl --user --no-block restart mihomo-refresh.service
  '';

  # Keep the panel's protected rules and the injected DIRECT rules in sync.
  ruleList = builtins.fromJSON (builtins.readFile ./mihomo-rules.json);

  # Tailscale must not depend on the proxy. With fake-ip, mihomo hands out a
  # synthetic address for controlplane.tailscale.com and remembers the mapping
  # in memory only. Every mihomo restart therefore invalidated the address
  # tailscaled had cached, the register request timed out, tailscaled reported
  # itself logged out, and the only way back was `tailscale up` minting a new
  # node key - i.e. a fresh browser login.
  #
  # Three settings keep it independent:
  #   * tailscale domains opt out of fake-ip, so the addresses tailscaled
  #     caches stay valid across mihomo restarts;
  #   * the control-plane ranges match DIRECT by IP, since the domain is gone
  #     from the connection once it is a plain address;
  #   * the same ranges are excluded from the TUN, so those packets skip mihomo
  #     entirely and keep working while it is down.
  fakeIpFilter = [
    "+.tailscale.com"
    "+.tailscale.io"
  ];

  routeExclude = [
    "192.200.0.0/24"
    "2606:b740:49::/48"
  ];

  # Compare the managed lists by value so a no-op also preserves YAML formatting.
  managedLists = "[.rules, .dns.fake-ip-filter, .tun.route-exclude-address] | @json";

  injectRules =
    reload:
    pkgs.writeShellScript "mihomo-inject-rules" ''
      set -eu
      cfg="''${1:-${configFile}}"
      [[ -f "$cfg" && -s "$cfg" ]] || exit 0

      # Both units run with Group=users. Avoid waking the path unit again
      # when clashtui's group and write permission are already correct.
      [[ -G "$cfg" ]] || chgrp "$(id -g)" "$cfg"
      (( 8#$(stat -c %a "$cfg") & 0020 )) || chmod g+w "$cfg"

      # Move existing DIRECT entries ahead of MATCH as well as adding missing
      # ones. Only TUN profiles need exclusions. Empty output means no change.
      original=$(stat -c '%i:%y' "$cfg")
      tmp=$(mktemp "$cfg.XXXXXXXX")
      trap 'rm -f "$tmp"' EXIT
      ${yq} '
        select(kind == "map")
        | (${managedLists}) as $before
        | ${builtins.toJSON ruleList} as $rules
        | .rules = ($rules + ((.rules // []) - $rules))
        | .dns.fake-ip-filter |= ((. // []) + (${builtins.toJSON fakeIpFilter} - (. // [])))
        | (if (.tun | kind) == "map" then
             .tun.route-exclude-address |= ((. // []) + (${builtins.toJSON routeExclude} - (. // [])))
           else . end)
        | select($before != (${managedLists}))
      ' "$cfg" > "$tmp"
      [[ -s "$tmp" ]] || exit 0
      # If clashtui replaced the profile while yq was reading it, let the
      # subsequent path event pick up the new version.
      [[ "$original" == "$(stat -c '%i:%y' "$cfg")" ]] || exit 0
      chmod --reference="$cfg" "$tmp"
      mv -fT "$tmp" "$cfg"

      ${lib.optionalString reload ''
        if ${pkgs.systemd}/bin/systemctl is-active --quiet mihomo.service; then
          ${curl} -fsS -m 10 -X PUT "http://127.0.0.1:9091/configs?force=true" \
            -H 'Content-Type: application/json' \
            -d '{"path":"${configFile}","payload":""}' >/dev/null
        fi
      ''}
    '';
in
{
  systemd.services.mihomo = {
    description = "Mihomo proxy daemon (clashtui-managed)";
    documentation = [ "https://wiki.metacubex.one/" ];
    after = [ "network-online.target" ];
    wants = [ "network-online.target" ];
    wantedBy = [ "multi-user.target" ];
    # Type=simple starts before the controller is ready. Mihomo runs its
    # post-up hook through sh after applying the configuration.
    path = [ pkgs.bash ];
    environment.CLASH_POST_UP = "${refreshBar} || true";
    serviceConfig = {
      User = primaryUser;
      Group = "users";
      StateDirectory = "mihomo";
      # clashtui's startup check expects the core config dir to be setgid and
      # group-writable, with every file in the same group and group-writable.
      # Keep the service's umask at 0002 so cache files mihomo creates match.
      StateDirectoryMode = "2770";
      UMask = "0002";
      ExecStart = "${pkgs.mihomo}/bin/mihomo -d ${stateDir} -f ${configFile}";
      ExecStartPre = injectRules false;
      ExecStopPost = "-${refreshBar}";
      Restart = "on-failure";
      RestartSec = 5;
      NoNewPrivileges = true;

      # TUN device creation, raw sockets and binding dns.listen on :53.
      AmbientCapabilities = [
        "CAP_NET_ADMIN"
        "CAP_NET_RAW"
        "CAP_NET_BIND_SERVICE"
      ];
      CapabilityBoundingSet = [
        "CAP_NET_ADMIN"
        "CAP_NET_RAW"
        "CAP_NET_BIND_SERVICE"
      ];
    };
  };

  # clashtui rewrites config.yaml and reloads through the API, which never
  # reaches ExecStartPre; the path unit covers those live regenerations.
  systemd.services.mihomo-rules = {
    description = "Re-add the DIRECT rules clashtui cannot inject";
    serviceConfig = {
      Type = "oneshot";
      User = primaryUser;
      Group = "users";
      ExecStart = injectRules true;
      ExecStartPost = "-${refreshBar}";
    };
  };

  systemd.paths.mihomo-rules = {
    wantedBy = [ "multi-user.target" ];
    pathConfig = {
      # Wait for the writer to close the file before inspecting the profile.
      PathChanged = configFile;
      Unit = "mihomo-rules.service";
    };
  };

  # clashtui owns config.yaml afterwards; seed it once and leave it alone.
  # clashtui repairs this on startup with sudo; do the same here without a
  # password prompt, and keep it repaired after every rebuild.
  system.activationScripts.mihomoSeed = ''
    install -d -o ${primaryUser} -g users -m 2770 ${stateDir}
    chgrp -R users ${stateDir}
    chmod -R g+w ${stateDir}
    chmod 2770 ${stateDir}
    if [ ! -e ${configFile} ] && [ -e ${stagingConfig} ]; then
      install -o ${primaryUser} -g users -m 0660 ${stagingConfig} ${configFile}
    fi
  '';

  # clashtui restarts the core through sudo; only this one unit is delegated.
  # Password prompts would otherwise suspend the TUI mid-operation.
  security.sudo-rs.extraRules = [
    {
      users = [ primaryUser ];
      commands = [
        # clashtui probes passwordless sudo with `sudo -n true`. Whitelist the
        # no-op so it skips its password prompt; the systemctl commands below
        # are the only privileged operations it then runs.
        {
          command = "/run/current-system/sw/bin/true";
          options = [ "NOPASSWD" ];
        }
        {
          command = "/run/current-system/sw/bin/systemctl start mihomo";
          options = [ "NOPASSWD" ];
        }
        {
          command = "/run/current-system/sw/bin/systemctl stop mihomo";
          options = [ "NOPASSWD" ];
        }
        {
          command = "/run/current-system/sw/bin/systemctl restart mihomo";
          options = [ "NOPASSWD" ];
        }
      ];
    }
  ];

  # Keep the tailnet on tailscale0 no matter which router grabs the default
  # route. mihomo's TUN (auto-route) installs its ip rules ahead of tailscale's
  # `5270: from all lookup 52`, so packets to 100.64.0.0/10 - tailnet peers and
  # MagicDNS at 100.100.100.100 alike - are pulled into the TUN and blackholed,
  # because only tailscale0 can reach those addresses. A higher-precedence rule
  # that looks the tailnet up in tailscale's table 52 fixes both at once, and
  # since table 52 holds no default route, everything else still falls through
  # to mihomo.
  systemd.services.mihomo-tailnet-bypass = lib.mkIf config.services.tailscale.enable {
    description = "Pin tailnet traffic to tailscale0 (survives TUN-based routers)";
    wantedBy = [ "multi-user.target" ];
    after = [ "tailscaled.service" ];
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
    };
    script = ''
      ${pkgs.iproute2}/bin/ip rule del to 100.64.0.0/10 lookup 52 priority 1000 2>/dev/null || true
      ${pkgs.iproute2}/bin/ip rule add to 100.64.0.0/10 lookup 52 priority 1000
      ${pkgs.iproute2}/bin/ip -6 rule del to fd7a:115c:a1e0::/48 lookup 52 priority 1000 2>/dev/null || true
      ${pkgs.iproute2}/bin/ip -6 rule add to fd7a:115c:a1e0::/48 lookup 52 priority 1000
    '';
  };
}

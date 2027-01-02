{ config, lib, pkgs, ... }:
# Desktop shortcuts for the mihomo service (nixos/services/mihomo.nix). Both scripts
# talk to the local REST API, so they never need root and take effect instantly.
let
  refresh = "${lib.getExe config.programs.noctalia.package} msg plugin wenjiu/mihomo-status:status all refresh";

  # Both keyboard and bar actions end here, including failed toggles when the
  # controller is down. A missing desktop must not change the command's result.
  toggle = name: body: pkgs.writeShellScriptBin name ''
    set -eu
    api=http://127.0.0.1:9091
    trap '${refresh} >/dev/null 2>&1 || true' EXIT
    ${body}
  '';

  # The bar icon shows successful changes. Only notify when Mihomo is unreachable.
  notify = pkgs.writeShellScript "mihomo-notify" ''
    exec ${pkgs.dbus}/bin/dbus-send --session --type=method_call \
      --dest=org.freedesktop.Notifications /org/freedesktop/Notifications \
      org.freedesktop.Notifications.Notify \
      string:mihomo uint32:0 string: string:mihomo "string:$1" \
      array:string: dict:string:variant: int32:2500
  '';

  tunToggle = toggle "mihomo-tun-toggle" ''
    json=$(${pkgs.curl}/bin/curl -sf -m 3 "$api/configs") || {
      ${notify} "mihomo 未运行"
      exit 1
    }
    if printf '%s' "$json" | ${pkgs.jq}/bin/jq -e '.tun.enable == true' >/dev/null; then
      want=false
    else
      want=true
    fi
    ${pkgs.curl}/bin/curl -sf -m 5 -X PATCH "$api/configs" \
      -H 'Content-Type: application/json' \
      -d "{\"tun\":{\"enable\":$want}}" >/dev/null
  '';

  # niri has no OS-level proxy setting (GLib ships no GNOME proxy resolver
  # module here, so gsettings proxy keys would be inert). "System proxy" is
  # therefore the routing switch: direct bypasses every proxy, rule sends
  # traffic through the subscription's rules again.
  proxyToggle = toggle "mihomo-proxy-toggle" ''
    json=$(${pkgs.curl}/bin/curl -sf -m 3 "$api/configs") || {
      ${notify} "mihomo 未运行"
      exit 1
    }
    mode=$(printf '%s' "$json" | ${pkgs.jq}/bin/jq -r '.mode')
    if [ "$mode" = "Direct" ] || [ "$mode" = "direct" ]; then
      new=rule
    else
      new=direct
    fi
    ${pkgs.curl}/bin/curl -sf -m 5 -X PATCH "$api/configs" \
      -H 'Content-Type: application/json' \
      -d "{\"mode\":\"$new\"}" >/dev/null
  '';
in
{
  home.packages = [
    tunToggle
    proxyToggle
  ];

  # The user manager knows the Wayland display and the Noctalia IPC socket.
  systemd.user.services.mihomo-refresh = {
    Unit.Description = "Refresh the Noctalia Mihomo indicator";
    Service = {
      Type = "oneshot";
      ExecCondition = "${pkgs.coreutils}/bin/test -S %t/noctalia-\${WAYLAND_DISPLAY}.sock";
      ExecStart = "-${refresh}";
    };
  };
}

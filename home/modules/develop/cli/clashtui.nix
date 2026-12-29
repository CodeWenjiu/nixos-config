{
  config,
  lib,
  pkgs,
  ...
}:
# clashtui fronts the system-wide mihomo service defined in nixos/services/mihomo.nix.
# The service runs as the interactive user so clashtui can write the core
# config without sudo; nixos/services/mihomo.nix keeps /var/lib/mihomo setgid and
# group-writable so clashtui's startup permission check stays quiet.
#
# clashtui rewrites these files at runtime, so they must stay plain files:
# a home.file symlink would make every save fail with EROFS.
let
  clashtuiDir = "${config.xdg.configHome}/clashtui";
  overrideDir = "${clashtuiDir}/mihomo";

  seedClashtui = pkgs.writeText "clashtui-config.yaml" ''
    mihomo:
      core:
        config_dir: /var/lib/mihomo
        bin_path: ${config.home.profileDirectory}/bin/mihomo
        config_path: /var/lib/mihomo/config.yaml
      core_service:
        service_name: mihomo
        is_user: false
    singbox:
      core:
        config_dir: /var/lib/mihomo
        bin_path: ${config.home.profileDirectory}/bin/mihomo
        config_path: /var/lib/mihomo/config.json
      core_service:
        service_name: mihomo
        is_user: false
    extra:
      edit_cmd: ""
      open_dir_cmd: xdg-open "%s"
  '';

  # Top-level keys clashtui merges into every generated profile. The gvisor
  # stack is pinned even while TUN is off: mihomo reports stack "Mips" for an
  # absent tun section, and clashtui 0.3.1 refuses to parse that value.
  seedOverride = pkgs.writeText "mihomo-override.yaml" ''
    external-controller: 127.0.0.1:9091
    mixed-port: 7898
    secret: ""
    profile:
      store-selected: true
    tun:
      enable: false
      stack: gvisor
      auto-route: false
  '';
in
{
  home.packages = [
    pkgs.clashtui
    pkgs.mihomo
  ];

  home.activation.clashtuiConfig = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    # clashtui only creates its per-core data directories on a first run (no
    # config.yaml yet). A config left by an older release skips that branch,
    # and the TUI then dies at startup with ENOENT while reading the missing
    # profiles/templates directories.
    run mkdir -p ${clashtuiDir} ${overrideDir} \
      ${overrideDir}/profiles ${overrideDir}/templates \
      ${clashtuiDir}/sing-box/profiles ${clashtuiDir}/sing-box/templates \
      ${clashtuiDir}/sing-box/proxy_providers
    if [ ! -e ${clashtuiDir}/config.yaml ]; then
      run cp ${seedClashtui} ${clashtuiDir}/config.yaml
      run chmod u+w ${clashtuiDir}/config.yaml
    elif grep -qx '  open_dir_cmd: nautilus %s' ${clashtuiDir}/config.yaml; then
      run ${pkgs.gnused}/bin/sed -i 's/^  open_dir_cmd: nautilus %s$/  open_dir_cmd: xdg-open "%s"/' ${clashtuiDir}/config.yaml
    fi
    if [ ! -e ${overrideDir}/core_override_config.yaml ]; then
      run cp ${seedOverride} ${overrideDir}/core_override_config.yaml
      run chmod u+w ${overrideDir}/core_override_config.yaml
    fi
    # Only mihomo is installed, so "Switch Core" in the SrvCtl tab can only
    # break things: it flips clashtui.db to sing-box, after which clashtui
    # polls the default sing-box controller 127.0.0.1:9090 and every API page
    # fails with "Connection refused". Pin the core type back on each rebuild.
    if [ -e ${clashtuiDir}/clashtui.db ]; then
      run ${pkgs.gnused}/bin/sed -i 's/^core_type: singbox$/core_type: mihomo/' ${clashtuiDir}/clashtui.db
    fi
  '';
}

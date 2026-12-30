{ pkgs }:
pkgs.writeShellApplication {
  name = "winc-agent-sync";
  runtimeInputs = with pkgs; [ coreutils jq rsync util-linux ];
  text = ''
    src=$1
    root=$2/plugins
    dir=$root/winc.agent
    state=$3/state.json

    # Use Winc's own locks for plugin installs and state updates.
    mkdir -p "$root"
    exec 9>>"$root/.winc-plugin-lock"
    flock 9
    if [[ -L "$dir" || ( -e "$dir" && ! -f "$dir/.nix-managed" ) ]]; then
      exit 0
    fi

    upgrade=
    if [[ ! -e "$dir" ]]; then
      mkdir "$dir"
      touch "$dir/.nix-managed"
    elif [[ -f "$dir/plugin.json" && ! -L "$dir/plugin.json" && -f "$state" && ! -L "$state" ]] &&
         jq -e '.plugins.enabled != false and .plugins.active["winc.agent"] == true' "$2/config.json" >/dev/null; then
      # Compare both manifests before replacing the old one. Winc derives
      # an additional codeActivation permission from the entry point and pages.
      upgrade=$(jq -ces '
        def policy: {id, type, manifestVersion, platforms, main, pages: .contributes.pages,
                     permissions: (.permissions | unique)};
        select(length == 2) | .[0] as $old | .[1] as $new
        | select($old.id == "winc.agent" and $old.type == "code" and $old.manifestVersion == 1
                 and ($old.permissions | type) == "array" and ($old.main | type) == "object"
                 and ($old | policy) == ($new | policy)
                 and ($old.version | type) == "string" and ($new.version | type) == "string"
                 and $old.version != $new.version)
        | {from: $old.version, to: $new.version, permissions: ($old.permissions | unique)}
      ' "$dir/plugin.json" "$src/plugin.json") || upgrade=
    fi

    # Winc skips symlinked plugins and writes local data alongside the files.
    rsync -rcp --chmod=u+w "$src/" "$dir/"
    [[ -n "$upgrade" ]] || exit 0

    exec 8>>"$3/state.lock"
    flock 8
    [[ -f "$state" && ! -L "$state" ]] || exit 0
    tmp=$(mktemp "$state.XXXXXX")
    trap 'rm -f -- "$tmp"' EXIT
    # Winc checks the full permission signature again when loading the plugin.
    # Only move the version of an existing approval, never rebuild its grants.
    if jq -es --argjson upgrade "$upgrade" '
      select(length == 1) | .[0]
      | select(.pluginSources["winc.agent"] == null)
      | .approvedPlugins["winc.agent"] as $approval
      | select($approval.version == $upgrade.from
               and ($approval.permissions | type) == "array"
               and ($approval.granted | type) == "array")
      | select(($approval.permissions | map(select((.kind? // "") != "codeActivation")) | unique)
               == $upgrade.permissions)
      | .approvedPlugins["winc.agent"].version = $upgrade.to
    ' "$state" > "$tmp"; then
      mv -T -- "$tmp" "$state"
    fi
  '';
}

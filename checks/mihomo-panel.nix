{ pkgs, noctalia }:
let
  plugin = ../home/desktop/noctalia/plugins/mihomo-status;
  mockCurl = pkgs.writeShellScriptBin "curl" ''
    cat <<'JSON'
    {"rules":[
      {"index":0,"type":"IPCIDR","payload":"2606:b740:49::/48","proxy":"DIRECT","extra":{"disabled":false}},
      {"index":1,"type":"DomainSuffix","payload":"tailscale.com","proxy":"DIRECT","extra":{"disabled":false}},
      {"index":2,"type":"Domain","payload":"test.example.org","proxy":"日本","extra":{"disabled":true,"hitCount":3}}
    ]}
    JSON
  '';
in
pkgs.runCommand "check-mihomo-panel"
  {
    nativeBuildInputs = [
      pkgs.luau
      pkgs.nushell
      mockCurl
      noctalia
    ];
  }
  ''
    export HOME="$TMPDIR"
    noctalia plugins lint ${plugin}
    luau-compile --null ${plugin}/*.luau

    # Noctalia loads local modules into the entry's Luau environment.
    # Supply the same globals and module paths without starting the shell.
    {
      echo 'local sources = {}'
      for src in ${plugin}/*.luau; do
        printf 'sources["./%s"] = [====[\n' "$(basename "$src")"
        cat "$src"
        printf '\n]====]\n'
      done
      cat ${./mihomo-panel.luau}
    } > test.luau
    luau test.luau

    cp ${plugin}/rules.nu .
    cp ${../nixos/services/mihomo-rules.json} managed.json
    nu --no-config-file -c '
      let first = (nu --no-config-file rules.nu mock q= 0 2 | from json)
      if $first.total != 3 or $first.rows.managed != [true true] { error make {msg: "Unprotected system rules"} }
      let next = (nu --no-config-file rules.nu mock q= 2 2 | from json)
      let hit = (nu --no-config-file rules.nu mock q=TEST 0 2 | from json)
      if $hit.total != 1 or $hit.rows != $next.rows or $hit.rows.0.index != 2 or $hit.rows.0.managed {
        error make {msg: "Rule indices changed during search or pagination"}
      }
    '
    touch "$out"
  ''

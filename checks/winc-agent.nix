{ pkgs }:
let
  syncAgent = import ../home/modules/develop/editor/winc-agent-sync.nix { inherit pkgs; };
in
pkgs.runCommand "check-winc-agent" {
  nativeBuildInputs = [ pkgs.jq syncAgent ];
} ''
  mkdir src config state
  dir=config/plugins/winc.agent
  cat > old.json <<'EOF'
  {"id":"winc.agent","type":"code","manifestVersion":1,"version":"1.1.1",
   "permissions":["edit","terminals","process"],"main":{"command":{"linux":"agent"}},
   "contributes":{"pages":[{"id":"agent","where":"panel"}]}}
  EOF
  jq '.version = "1.1.5" | .permissions |= reverse | .contributes.settings = {"conciseChat":true}' old.json > src/plugin.json
  echo '{"plugins":{"enabled":true,"active":{"winc.agent":true}}}' > enabled.json
  cp enabled.json config/config.json
  cat > approved.json <<'EOF'
  {"approvedPlugins":{"winc.agent":{"version":"1.1.1",
   "permissions":["edit","terminals","process",{"kind":"codeActivation","signature":"entry"}],
   "granted":["edit",{"kind":"codeActivation","signature":"entry"}],"pending":["process"]},
   "another.plugin":{"version":"1"}},"recent":["project"]}
  EOF
  sync_agent() {
    winc-agent-sync src config state
  }

  # A first install must not create an approval.
  sync_agent
  test -f "$dir/.nix-managed"
  test ! -e state/state.json
  touch "$dir/local-data"

  # Only the version moves. Revoked and pending permissions stay as they were.
  cp old.json "$dir/plugin.json"
  cp approved.json state/state.json
  sync_agent
  cmp src/plugin.json "$dir/plugin.json"
  cmp enabled.json config/config.json
  test -f "$dir/local-data"
  jq -e --slurpfile old approved.json '
    . == ($old[0] | .approvedPlugins["winc.agent"].version = "1.1.5")
  ' state/state.json >/dev/null
  cp state/state.json after.json
  sync_agent
  cmp after.json state/state.json

  expect_no_transfer() {
    jq "$1" old.json > "$dir/plugin.json"
    jq "$2" approved.json > before.json
    cp before.json state/state.json
    sync_agent
    cmp src/plugin.json "$dir/plugin.json"
    cmp before.json state/state.json
  }
  expect_no_transfer '.permissions -= ["process"]' .
  expect_no_transfer '.main.command.linux = "other"' .
  expect_no_transfer '.contributes.pages = []' .
  expect_no_transfer . 'del(.approvedPlugins["winc.agent"])'
  expect_no_transfer . '.approvedPlugins["winc.agent"].version = "1.0.0"'
  expect_no_transfer . '.approvedPlugins["winc.agent"].permissions -= ["process"]'
  expect_no_transfer . '.pluginSources["winc.agent"] = {"url":"manual"}'
  jq '.plugins.active["winc.agent"] = false' enabled.json > config/config.json
  expect_no_transfer . .
  jq -e '.plugins.active["winc.agent"] == false' config/config.json >/dev/null

  # Manually installed and symlinked copies are left alone.
  cp enabled.json config/config.json
  cp old.json "$dir/plugin.json"
  mv "$dir" manual
  ln -s "$PWD/manual" "$dir"
  sync_agent
  cmp old.json manual/plugin.json
  unlink "$dir"
  mv manual "$dir"
  unlink "$dir/.nix-managed"
  sync_agent
  cmp old.json "$dir/plugin.json"
  cmp before.json state/state.json
  touch "$out"
''

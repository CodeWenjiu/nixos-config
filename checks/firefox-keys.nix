{ pkgs }:
let
  shortcuts = ../home/modules/media/firefox-keys.nu;
in
pkgs.runCommand "check-firefox-keys" { nativeBuildInputs = [ pkgs.nushell pkgs.jq ]; } ''
  export HOME="$PWD"
  mkdir profile
  echo '{"key_restoreLastClosedTabOrWindowOrSession":{"modifiers":"accel,shift","key":"T"}}' > original.json
  cp original.json profile/customKeys.json
  configure_keys() {
    nu --no-config-file ${shortcuts} "$PWD/profile" vi-tabs@protonmail.com
  }

  configure_keys
  cmp original.json profile/customKeys.json.before-nix
  jq -e --slurpfile old original.json '
    . == ($old[0] + {
      focusURLBar2: {modifiers:"alt,shift", key:"L"},
      key_copyTabURL: {modifiers:"alt,shift", key:"C"},
      key_undoCloseTab: {modifiers:"alt,shift", key:"U"}
    })
  ' profile/customKeys.json >/dev/null
  jq -e '
    .commands["navigate-tab-right"].precedenceList[0].value.shortcut == "Alt+Shift+J" and
    .commands["navigate-tab-left"].precedenceList[0].value.shortcut == "Alt+Shift+K"
  ' profile/extension-settings.json >/dev/null

  cp -r profile first
  configure_keys
  diff -r first profile
  touch "$out"
''

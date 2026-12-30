{ pkgs, rscode }:
let
  profile = import ../home/modules/develop/editor/rscode/profile.nix {
    inherit pkgs rscode;
    desktopFont = "Test Font";
  };
in
pkgs.runCommand "check-rscode" { nativeBuildInputs = [ pkgs.jq rscode ]; } ''
  export HOME="$PWD" XDG_CONFIG_HOME="$PWD/.config"
  user=.rscode/User
  mkdir -p "$user" .config/winc/themes
  sed 's/{{[^}]*}}/#123456/g' ${../home/desktop/noctalia/winc.json} > .config/winc/themes/noctalia-dark.json
  cat > "$user/settings.json" <<'JSON'
  {
    // Existing JSONC, including a language-specific setting.
    "[nix]": { "editor.rulers": [80] },
    "terminal.integrated.commandsToSkipShell": ["local.command"],
  }
  JSON
  echo '[{"key":"alt+h","command":"local.override"}]' > "$user/keybindings.json"
  echo '{"test":{"translations":{"vscode":"keep"}}}' > .rscode/languagepacks.json
  cp "$user/settings.json" original
  ${profile.setup}
  cmp original "$user/settings.json.before-nix"
  jq -e '."editor.fontFamily" == "Test Font" and
    ."[nix]" == {"editor.rulers":[80],"editor.defaultFormatter":"jnoortheen.nix-ide","editor.tabSize":2} and
    ."terminal.integrated.commandsToSkipShell" == ["local.command","workbench.view.explorer"]' "$user/settings.json"
  jq -e '.[-1].command == "local.override" and any(.[]; .key == "alt+j" and .command == "workbench.action.terminal.focus")' "$user/keybindings.json"
  jq -e '.locale == "zh-cn"' .rscode/argv.json
  jq -e '.test.translations.vscode == "keep"' .rscode/languagepacks.json
  translation=$(jq -er '."zh-cn".translations.vscode' .rscode/languagepacks.json)
  test -s "$translation"
  # Exercise the GUI's locale resolution before the first extension scan.
  # An invalid --goto exits before a window is created, with a translated error.
  message=$(jq -er '.contents["vs/platform/environment/node/argvHelper"].gotoValidation' "$translation")
  if GPUI_HEADLESS=1 ${rscode}/lib/rscode/rscode --goto invalid:x 2>startup.log; then
    exit 1
  fi
  grep -F -- "$message" startup.log
  jq -e '.colors["editor.background"] == "#123456" and .colors["terminal.ansiBrightWhite"] == "#123456"' .rscode/${profile.themePath}
  jq -e '.colors["editor.background"] | startswith("{{")' ${profile.template}
  jq -r '.extensions | keys[]' ${profile.profile} > expected
  rscode --list-extensions | sort > actual
  diff -u expected actual
  for path in $(jq -r '.settings | .. | strings | select(startswith("/nix/store/"))' ${profile.profile}); do
    test -x "$path"
  done
  files=("$user"/*.json .rscode/argv.json .rscode/languagepacks.json .rscode/extensions/extensions.json)
  stat -c '%i:%z' "''${files[@]}" > before
  ${profile.setup}
  stat -c '%i:%z' "''${files[@]}" > after
  cmp before after
  touch "$out"
''

{ pkgs }:
let
  migrate = ../home/desktop/noctalia/managed-settings.nu;
in
pkgs.runCommand "check-noctalia-settings" { nativeBuildInputs = [ pkgs.nushell ]; } ''
  cat > original.toml <<'TOML'
  [bar.main]
  font_family = "Fira Code"
  layer = "top"
  start = ["cat"]
  end = ["tray"]
  thickness = 36
  [shell]
  font_family = "Fira Code"
  telemetry_enabled = false
  [plugins]
  enabled = ["noctalia/timer", "wenjiu/mihomo-status", "other/keep"]
  [theme.templates]
  builtin_ids = ["ghostty", "cava", "niri"]
  community_ids = ["obsidian", "zed", "vscode", "steam"]
  [widget.cat]
  type = "noctalia/bongocat:cat"
  [widget.wallhaven]
  type = "custom:photos"
  TOML

  cp original.toml settings.toml
  nu --no-config-file ${migrate} "$PWD/settings.toml"
  cmp original.toml settings.toml.before-nix
  nu --no-config-file -c '
    let before = (open original.toml)
    let expected = ($before
      | reject bar.main.font_family bar.main.layer bar.main.start bar.main.end shell.font_family widget.cat
      | update plugins.enabled ["noctalia/timer" "wenjiu/mihomo-status" "other/keep" "wenjiu/mail"]
      | update theme.templates.builtin_ids ["ghostty" "niri"]
      | update theme.templates.community_ids ["obsidian" "steam"])
    if (open settings.toml) != $expected { error make {msg: "Unexpected GUI settings after migration"} }
  '
  before=$(stat -c '%i:%z' settings.toml)
  nu --no-config-file ${migrate} "$PWD/settings.toml"
  test "$(stat -c '%i:%z' settings.toml)" = "$before"
  echo 'shell.telemetry_enabled = false' > no-overrides.toml
  nu -n ${migrate} "$PWD/no-overrides.toml"
  test ! -e no-overrides.toml.before-nix
  touch "$out"
''

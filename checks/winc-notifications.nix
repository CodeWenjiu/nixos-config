{ pkgs }:
let
  editor = ../home/modules/develop/editor;
  permission = pkgs.writeShellScript "permission" ''
    echo permission >> events
  '';
  completion = pkgs.writeShellScript "completion" ''
    echo completion >> events
    echo "Helper output must not reach ACP"
  '';
  niri = pkgs.writeShellScriptBin "niri" ''
    if [[ "$*" == 'msg -j windows' ]]; then
      cat windows.json
    else
      printf '%s\n' "$@" > action
    fi
  '';
  notify = pkgs.writeShellScriptBin "notify-send" ''
    [[ "$*" == *'default=返回 Winc'* && "$*" == *'Test Project · 任务完成'* ]] || exit 1
    if [[ "$CLICK" == closed ]]; then
      echo '[]' > windows.json
      echo default
    else
      echo "$CLICK"
    fi
  '';
in
pkgs.runCommand "check-winc-notifications" {
  nativeBuildInputs = [ pkgs.nushell niri notify ];
} ''
  export HOME="$PWD"
  mkdir 'Test Project'
  cd 'Test Project'
  cat > stream <<'EOF'
  {"id":0,"method":"session/request_permission"}
  {"id":1,"result":{"stopReason":"end_turn"}}
  {"id":2,"result":{"stopReason":"cancelled"}}
  {"id":3,"error":{},"result":{"stopReason":"end_turn"}}
  {"method":"session/update","params":{"text":"stopReason"}}
  EOF
  nu -n ${editor}/winc-acp.nu "$$" ${permission} ${completion} cat < stream > forwarded
  cmp stream forwarded
  printf 'permission\ncompletion\n' | cmp - events

  # Two windows share the Winc process. A different instance has the same title.
  cat > windows.json <<'EOF'
  [{"id":1,"pid":17,"app_id":"winc","title":"Other","is_focused":true},
   {"id":2,"pid":17,"app_id":"winc","title":"Test Project — main"},
   {"id":3,"pid":18,"app_id":"winc","title":"Test Project"}]
  EOF
  run_notification() {
    CLICK="$1" nu -n ${editor}/winc-notify.nu 17 /winc
  }
  run_notification dismiss
  test ! -e action
  run_notification default
  printf '%s\n' msg action focus-window --id 2 | cmp - action
  : > action
  run_notification closed
  test ! -s action

  # An alias requires Winc to resolve the full folder, even when it contains spaces.
  echo '[{"id":2,"pid":17,"app_id":"winc","title":"Alias"}]' > windows.json
  run_notification default
  printf '%s\n' msg action spawn -- /winc -- "$PWD" | cmp - action
  touch "$out"
''

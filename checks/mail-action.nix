{ pkgs }:
let
  action = ../home/modules/media/mail/action.nu;
  mock = pkgs.writeShellScriptBin "himalaya" ''
    set -eu
    case "$*" in
      "message "*)
        # The body is piped, never a command argument.
        test "$(cat)" = "draft text"
        if [[ " $* " == *" --send "* ]]; then
          printf '%s\n' "$*" >> sent
        else
          [[ " $* " == *" --json "* ]]
          printf '%s\n' '{"from":"test@example.org","to":["reply@example.org"],"subject":"Re: Test","cc":[],"bcc":[],"body":"draft text"}'
        fi ;;
      "attachment list "*)
        if [[ "$*" == *unsafe ]]; then
          printf '%s\n' '{"attachments":[{"id":"3","filename":"../doc.txt","size":4}]}'
        else
          printf '%s\n' '{"attachments":[{"id":"3","filename":"doc.txt","size":4}]}'
        fi ;;
      "attachment download "*)
        test "$5" = --dir
        test "$7 $8 $9" = "-- 123 3"
        printf data > "$6/doc.txt" ;;
      *) exit 1 ;;
    esac
  '';
in
pkgs.runCommand "check-mail-action" { nativeBuildInputs = [ pkgs.nushell mock ]; } ''
  export HOME="$PWD" XDG_DOWNLOAD_DIR="$PWD/Downloads"
  nu -n -c '
    source ${action}
    let cancel = {|prompt| if ($prompt | str starts-with "正文") { "draft text" } else { "" } }
    mail-action reply work "123" $cancel
    if ("sent" | path exists) { error make {msg: "Cancelled mail was sent"} }
    let yes = {|prompt| match ($prompt | split chars | take 2 | str join) {
        "确认" => "send"
        "收件" => "reply@example.org"
        "主题" => "Re: Test"
        _ => "draft text"
    }}
    mail-action compose "" "" $yes
    mail-action reply work "123" $yes
    let refused = try { mail-action attachments work unsafe {|p| "all" }; false } catch { true }
    if not $refused or ("Downloads" | path exists) { error make {msg: "Unsafe filename accepted"} }
    mail-action attachments work "123" {|p| "3" }
    mail-action attachments work "123" {|p| "all" }
  '
  test "$(wc -l < sent)" = 2
  grep -Fx "message compose --to=reply@example.org --subject=Re: Test --send" sent
  grep -Fx "message reply --posting-style none --account=work --to=reply@example.org --subject=Re: Test --send -- 123" sent
  test "$(find Downloads -name doc.txt | wc -l)" = 2
  touch "$out"
''

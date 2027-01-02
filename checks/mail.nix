{ pkgs }:
let
  mail = ../home/modules/media/mail;
  keyring = pkgs.writeShellScriptBin "secret-tool" ''
    test "$1" = store && test "$6" != third
  '';
  session = pkgs.writeShellScriptBin "systemctl" ''
    test "$*" = "--user restart carillon.service"
  '';
  # Exercise the actual hook against a stand-in IPC client.
  refresh = (import mail {
    inherit pkgs;
    inherit (pkgs) lib;
    config.programs.noctalia.package = pkgs.writeShellScriptBin "noctalia" ''
      [[ -z "$sender$subject" ]] || exit 1
      printf '%s\n' "$*" >> "$XDG_RUNTIME_DIR/ipc"
    '';
  }).systemd.user.services.carillon.Service.ExecStartPost;
  # Let Himalaya parse the generated accounts. Stub every network operation,
  # with one unavailable account and more unread mail than fits in a page.
  imap = pkgs.writeShellScriptBin "himalaya" ''
    echo "$*" >> "$HOME/queries"
    case " $* " in
      *" account list "*) exec ${pkgs.himalaya}/bin/himalaya "$@" ;;
      *" personal "*) exit 1 ;;
      *" imap status "*)
        [[ -z "$FAIL_STATUS" ]] || exit 1
        [[ " $* " == *" Incoming "* ]] || exit 1
        echo '{"messages":100,"unseen":37,"uid_validity":4242}'
        exit 0 ;;
      *" envelope list "*)
        if [[ " $* " == *" -s 2 "* ]]; then set -- 15 14; else set -- 15 14 13; fi ;;
      *" imap search "*)
        [[ " $* " == *" -m Incoming --unseen "* ]] || exit 1
        echo '{"uid_mode":true,"ids":[{"id":9},{"id":15},{"id":13}]}'
        exit 0 ;;
      *" imap fetch "*)
        [[ " $* " == *" -m Incoming --flags --envelope --internal-date -- 15,13,9 "* ]] || exit 1
        echo '{"messages":[
          {"uid":9,"flags":["\\Seen"],"envelope":{"subject":"Just read"}},
          {"uid":13,"flags":[],"envelope":{"date":null,"from":[]},"internal_date":"2025-12-12T16:13:00Z"},
          {"uid":15,"flags":["\\Flagged"],"envelope":{"date":"Fri, 12 Dec 2025 16:15:00 +0000","from":["Example <work@example.org>"],"subject":"Example"}}
        ]}'
        exit 0 ;;
      *) exit 1 ;;
    esac
    printf '{"envelopes":['
    sep=
    for id in "$@"; do
      printf '%s{"id":"%s","flags":[],"date":"2025-12-12T16:%s:00Z","subject":"Example","from":[{"email":"work@example.org"}]}' "$sep" "$id" "$id"
      sep=,
    done
    echo ']}'
  '';
in
pkgs.runCommand "check-mail" {
  nativeBuildInputs = [ keyring session pkgs.nushell pkgs.himalaya pkgs.localApps.carillon pkgs.jq ];
} ''
  set -o pipefail
  export HOME="$PWD" XDG_CONFIG_HOME="$PWD/config" XDG_DATA_HOME="$PWD/data" XDG_CACHE_HOME="$PWD/cache"
  panel() { nu --no-config-file ${mail}/panel.nu "$@"; }
  panel counts | jq -e '.accounts == []'
  panel sync | jq -e '.accounts == []'

  # Exercise the actual parsers without a session bus or a network connection.
  nu -n ${mail}/add.nu personal example@qq.com
  nu -n ${mail}/add.nu work example@163.com
  config="$XDG_CONFIG_HOME/himalaya/config.toml"
  test "$(stat -c %a "$config")" = 600
  cp "$config" original
  if nu -n ${mail}/add.nu third example@gmail.com; then exit 1; fi
  cmp original "$config"
  printf '\n[accounts.work.mailbox.alias]\ninbox = "Incoming"\n' >> "$config"
  nu -n ${mail}/watch.nu "$config" "$PWD/watch.toml" /stub/refresh
  himalaya account list --json | jq -e '
    [.accounts[] | select(.default).name] == ["personal"] and
    all(.accounts[]; .backends == ["imap", "smtp"])'
  carillon -c watch.toml account list --json | jq -e '
    [.accounts[].name] == ["personal", "work"] and
    all(.accounts[]; .backends == ["imap"] and .notBuilt == [])'
  nu -n -c '
    let a = (open watch.toml).accounts
    if $a.work.imap.sasl-ir != false or not $a.personal.imap.id.auto { exit 1 }
    if $a.work.imap.sasl.plain.password != {command: [secret-tool lookup service himalaya account work]} { exit 1 }
    if $a.work.imap.mailbox != "Incoming" or $a.personal.imap.mailbox != "INBOX" { exit 1 }
    for name in [personal work] {
      let hooks = ($a | get $name | get imap.hooks)
      if ($hooks.on-message-add.notify.summary | is-empty) { exit 1 }
      let events = {on-message-add: add, on-message-remove: remove, on-flag-add: flag-add, on-flag-remove: flag-remove}
      for event in ($events | transpose key action) {
        if ($hooks | get $event.key | get command) != ["/stub/refresh" $event.action $name] { exit 1 }
      }
      for event in [on-flag-add on-flag-remove] {
        if ($hooks | get $event | get flags) != [Seen Flagged] { exit 1 }
      }
    }
  '
  cat > custom.toml <<EOF
  [accounts."工作_2".imap]
  server = "imaps://example.org"
  [accounts."legacy account".imap]
  server = "imaps://example.org"
  EOF
  nu -n ${mail}/watch.nu custom.toml custom-watch.toml /stub/refresh
  nu -n -c '
    let a = (open custom-watch.toml).accounts
    if $a."工作_2".imap.hooks.on-message-add.command != ["/stub/refresh" add "工作_2"] { exit 1 }
    if $a."legacy account".imap.hooks.on-message-add.command != ["/stub/refresh"] { exit 1 }
  '
  checkEvent() {
    local expected="$1"
    shift
    : > ipc
    XDG_RUNTIME_DIR="$PWD" sender=private subject=private ${refresh} "$@"
    test "$(cat ipc)" = "msg plugin wenjiu/mail:counts all $expected"
  }
  checkEvent refresh
  id=13 checkEvent "added 工作_2 13" add 工作_2
  id=13 checkEvent "changed work" remove work
  id=13 flag=Seen checkEvent "seen work 13" flag-add work
  id=13 flag=Seen checkEvent "unseen work 13" flag-remove work
  id=13 flag=Flagged checkEvent "star work 13" flag-add work
  id=13 flag=Flagged checkEvent "unstar work 13" flag-remove work
  id=13 flag=Other checkEvent "changed work" flag-add work
  id="13 14" checkEvent "changed work" add work
  id=4294967296 checkEvent "changed work" add work
  PATH="${imap}/bin:$PATH" panel counts | jq -e '
    (.accounts | sort_by(.name) | map([.name, .unread, .error])) ==
    [["personal", null, true], ["work", 37, false]]'
  PATH="${imap}/bin:$PATH" panel list all | jq -e '
    .failed == ["personal"] and ([.messages[].account] | unique) == ["work"]'
  PATH="${imap}/bin:$PATH" panel sync | jq -e '
    .accounts | sort_by(.name) |
    .[0].error and .[0].messages == null and
    .[1].name == "work" and .[1].unread == 37 and .[1].validity == "4242" and
    .[1].messages[0].stamp == ("2025-12-12T16:15:00Z" | fromdateiso8601)'

  # Carillon may report additions in any order. An exact delta only needs
  # one envelope fetch. A UIDVALIDITY reset or a UID mismatch needs a snapshot.
  : > queries
  PATH="${imap}/bin:$PATH" panel sync work 4242 14,15 | jq -e '
    [.accounts[].name] == ["work"] and .accounts[0].delta and
    [.accounts[0].messages[].id] == ["15", "14"]'
  test "$(grep -c "envelope " queries)" = 1
  checkMailSnapshot() {
    PATH="${imap}/bin:$PATH" panel sync work "$@" | jq -e '
      [.accounts[].name] == ["work"] and .accounts[0].delta == false and
      [.accounts[0].messages[].id] == ["15", "14", "13"]'
  }
  checkMailSnapshot 4241 14,15
  checkMailSnapshot 4242 14,16
  FAIL_STATUS=1 PATH="${imap}/bin:$PATH" panel sync work | jq -e '
    .accounts[0] | .error and .unread == null and
    [.messages[].id] == ["15", "14", "13"]'
  if grep -q ' search ' queries; then exit 1; fi
  PATH="${imap}/bin:$PATH" panel list unread work | jq -e '
    .failed == [] and [.messages[].id] == ["15", "13"] and
    .messages[0].starred and .messages[1].stamp > 0'
  if grep -q personal queries; then exit 1; fi

  # Different time zone offsets make a lexical date sort give the wrong order.
  # The same ID in each account must still address two independent messages.
  mkdir -p {first,second}/{cur,new,tmp}
  mkdir -p first/.Archive/{cur,new,tmp} second/.Trash/{cur,new,tmp}
  cat > "$config" <<EOF
  mailbox.alias.inbox = "."
  mailbox.alias.archive = ".Archive"
  mailbox.alias.trash = ".Trash"
  [accounts.work]
  default = true
  maildir.root = "$PWD/first"
  [accounts.personal]
  maildir.root = "$PWD/second"
  EOF
  printf '%s\r\n' 'From: a@example.org' 'Date: Fri, 12 Dec 2025 20:30:00 +0800' \
    'Subject: First' "" 'Work body' > first/new/123.test
  printf '%s\r\n' 'From: b@example.org' 'Date: Fri, 12 Dec 2025 16:30:00 +0000' \
    'Subject: Second' 'Content-Type: text/html' "" \
    '<script>hidden</script><p>Personal body</p><img src="https://example.org/pixel">' > second/cur/123.test:2,S
  nu -n -c 'source ${mail}/inbox.nu; mail-inbox | to json' | jq -e '
    map([.account, .unread]) == [["personal", false], ["work", true]]'
  panel list all | jq -e '
    .failed == [] and [.messages[] | [.account, .id, .unread]] ==
    [["personal", "123.test", false], ["work", "123.test", true]]'
  panel list all personal | jq -e '[.messages[].subject] == ["Second"]'
  panel read personal 123.test | jq -e '.text == "Personal body"'
  panel read work 123.test | jq -e '.text | contains("Work body")'
  panel list unread | jq -e '[.messages[].subject] == ["First"]'
  panel seen work 123.test | jq -e '.ok'
  panel list unread | jq -e '.failed == [] and .messages == []'
  panel unseen work 123.test | jq -e '.ok'
  panel star work 123.test | jq -e '.ok'
  panel list all | jq -e '[.messages[].starred] == [false, true]'
  panel unstar work 123.test | jq -e '.ok'
  panel list unread work | jq -e '[.messages[].starred] == [false]'
  panel counts | jq -e '(.accounts | sort_by(.name) | map(.unread)) == [0, 1]'

  # A missing Trash must not fall back to deleting the original message.
  if panel trash work 123.test; then exit 1; fi
  panel archive work 123.test | jq -e '.ok'
  panel trash personal 123.test | jq -e '.ok'
  himalaya envelope list -a work -m archive --json | jq -e '[.envelopes[].subject] == ["First"]'
  himalaya envelope list -a personal -m trash --json | jq -e '[.envelopes[].subject] == ["Second"]'
  panel list all | jq -e '.failed == [] and .messages == []'

  # The most recent unread messages can lie outside the first page.
  printf '%s\r\n' 'Date: Fri, 12 Dec 2025 01:00:00 +0000' 'Subject: Older' "" 'Body' > first/new/1.old
  for n in {1..20}; do
    printf '%s\r\n' 'Date: Sat, 13 Dec 2025 18:00:00 +0000' 'Subject: Newer' "" 'Body' > "first/cur/$n.new:2,S"
  done
  panel sync work | jq -e '
    .accounts[0] | .unread == 1 and (.messages | length) == 20 and
    all(.messages[]; .unread == false)'
  panel list unread work | jq -e '[.messages[].subject] == ["Older"]'
  touch "$out"
''

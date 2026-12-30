{ pkgs }:
let
  mail = ../home/modules/media/mail;
  keyring = pkgs.writeShellScriptBin "secret-tool" ''
    test "$1" = store && test "$6" != third
  '';
  session = pkgs.writeShellScriptBin "systemctl" ''
    test "$*" = "--user restart carillon.service"
  '';
in
pkgs.runCommand "check-mail" {
  nativeBuildInputs = [ keyring session pkgs.nushell pkgs.himalaya pkgs.localApps.carillon pkgs.jq ];
} ''
  export HOME="$PWD" XDG_CONFIG_HOME="$PWD/config"
  # Exercise the actual parsers without a session bus or a network connection.
  nu -n ${mail}/add.nu personal example@qq.com
  nu -n ${mail}/add.nu work example@163.com
  config="$XDG_CONFIG_HOME/himalaya/config.toml"
  test "$(stat -c %a "$config")" = 600
  cp "$config" original
  if nu -n ${mail}/add.nu third example@gmail.com; then exit 1; fi
  cmp original "$config"
  nu -n ${mail}/watch.nu "$config" "$PWD/watch.toml"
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
  '

  # Different time zone offsets make a lexical date sort give the wrong order.
  mkdir -p {first,second}/{cur,new,tmp}
  cat > "$config" <<EOF
  mailbox.alias.inbox = "."
  [accounts.work]
  default = true
  maildir.root = "$PWD/first"
  [accounts.personal]
  maildir.root = "$PWD/second"
  EOF
  printf 'From: a@example.org\r\nDate: Fri, 12 Dec 2025 20:30:00 +0800\r\n\r\nA\r\n' > first/new/123.test
  printf 'From: b@example.org\r\nDate: Fri, 12 Dec 2025 16:30:00 +0000\r\n\r\nB\r\n' > second/cur/456.test:2,S
  nu -n -c 'source ${mail}/inbox.nu; mail-inbox | to json' | jq -e '
    map([.account, .unread]) == [["personal", false], ["work", true]]'
  touch "$out"
''

{ pkgs, inputNames }:
let
  commands = ../home/modules/develop/cli/sysup.nu;
  nix = pkgs.writeShellScriptBin "nix" ''
    echo "$*" >> calls
    [[ "$*" != "''${FAIL_ON:-}" ]]
  '';
  expected = pkgs.writeText "sysup-inputs" (
    pkgs.lib.concatMapStrings (name: "flake update ${name}\n") inputNames
  );
in
pkgs.runCommand "check-sysup" { nativeBuildInputs = [ pkgs.nushell nix ]; } ''
  export HOME="$PWD" LC_ALL=C

  # Every direct flake input must occur exactly once across the two groups.
  nu -n -c 'source ${commands}; sysup-core; sysup-extra'
  sort calls | diff -u ${expected} -

  for command in sysup sysup-all; do
    : > calls
    nu -n -c "source ${commands}; $command"
    printf '%s\n' 'flake update' 'run .#update-pkgs' | diff -u - calls
  done

  : > calls
  if FAIL_ON='flake update' nu -n -c 'source ${commands}; sysup'; then
    exit 1
  fi
  echo 'flake update' | diff -u - calls
  touch "$out"
''

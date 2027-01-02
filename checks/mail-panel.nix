{ pkgs, noctalia }:
let
  plugin = ../home/desktop/noctalia/plugins/mail;
in
pkgs.runCommand "check-mail-panel"
  { nativeBuildInputs = [ pkgs.luau noctalia ]; }
  ''
    export HOME="$TMPDIR"
    noctalia plugins lint ${plugin}
    luau-compile --null ${plugin}/*.luau
    {
      echo 'local sources = {}'
      for src in ${plugin}/*.luau; do
        printf 'sources["./%s"] = [====[\n' "$(basename "$src")"
        cat "$src"
        printf '\n]====]\n'
      done
      cat ${./mail-panel.luau}
    } > test.luau
    luau test.luau
    touch "$out"
  ''

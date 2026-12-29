{
  pkgsLazy,
  pkgs,
  lib,
  ...
}:
let
  # WeChat probes for nautilus before falling back to ShowItems with a bare
  # path. Strata expects a URI on D-Bus, but accepts paths on its CLI.
  revealInStrata = pkgs.writeShellScriptBin "nautilus" ''
    if [[ "$1" == --select ]]; then
      shift
    fi
    exec ${lib.getExe pkgs.localApps.strata} -- "$@"
  '';
  wechatWithStrata = pkgs.symlinkJoin {
    inherit (pkgsLazy.wechat) pname version meta;
    paths = [ pkgsLazy.wechat ];
    nativeBuildInputs = [ pkgs.makeWrapper ];
    postBuild = ''
      wrapProgram "$out/bin/wechat" --prefix PATH : ${lib.makeBinPath [ revealInStrata pkgs.which ]}
    '';
  };
in
{
  home.packages = with pkgs; [
    wechatWithStrata
    pkgsLazy.discord
    qq

    guvcview
  ];
}

{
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
    inherit (pkgs.wechat) pname version meta;
    paths = [ pkgs.wechat ];
    nativeBuildInputs = [ pkgs.makeWrapper ];
    postBuild = ''
      wrapProgram "$out/bin/wechat" --prefix PATH : ${lib.makeBinPath [ revealInStrata pkgs.which ]}
    '';
  };
in
{
  # wechat: pinned to the lazily-updated nixpkgs pool (main pool's new
  # versions have flaky download URLs)
  wenjiu.lazyPackages = [ "wechat" "discord" ];

  home.packages = with pkgs; [
    wechatWithStrata
    discord
    # telegram-desktop
    qq

    guvcview
  ];
}

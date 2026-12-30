{
  config,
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

  # VLC needs its own libffmpeg.so. Nixpkgs pins WMPF's incompatible copy
  # by absolute path, so it is unaffected by the wrapper's search path.
  # Let the WeChat launcher select text-input-v3 on Wayland and use
  # XMODIFIERS on X11. An inherited QT_IM_MODULE overrides that choice.
  wechatWithStrata = pkgs.symlinkJoin {
    inherit (pkgsLazy.wechat) pname version meta;
    paths = [ pkgsLazy.wechat ];
    nativeBuildInputs = [ pkgs.makeWrapper ];
    postBuild = ''
      wrapProgram "$out/bin/wechat" \
        --unset QT_IM_MODULE \
        --prefix PATH : ${revealInStrata}/bin \
        --prefix LD_LIBRARY_PATH : ${pkgsLazy.wechat}/opt/wechat/vlc_plugins/codec
    '';
  };

  # Load the video helper inside QQ, after the clipboard bridge starts Xvfb.
  qqVideo = pkgs.localApps.qq-video.override { mpv = config.programs.mpv.finalPackage; };
  qqWayland = pkgs.writeShellScript "qq-wayland" ''
    export LD_PRELOAD="${qqVideo}/lib/libqq-video.so''${LD_PRELOAD:+:$LD_PRELOAD}"
    exec ${pkgs.qq}/bin/qq "$@"
  '';
  # Keep the original desktop entry (Exec=qq %U) and wrap just its command.
  qqLauncher = pkgs.writeShellScript "qq" ''
    if [[ -n ''${WAYLAND_DISPLAY:-} ]]; then
      exec ${lib.getExe pkgs.localApps.qq-wayland-clipboard} ${qqWayland} "$@"
    fi
    exec ${pkgs.qq}/bin/qq "$@"
  '';
  qqWithWayland = pkgs.symlinkJoin {
    inherit (pkgs.qq) pname version meta;
    paths = [ pkgs.qq ];
    postBuild = ''
      ln -sfn ${qqLauncher} "$out/bin/qq"
    '';
  };
in
{
  home.packages = [
    wechatWithStrata
    pkgsLazy.discord
    qqWithWayland
  ];
}

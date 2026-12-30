{ pkgs, source, mpv }:
let
  # QQ's clipboard bridge sets DISPLAY to a private 1x1 Xvfb server.
  player = pkgs.writeShellScript "qq-mpv" ''
    unset DISPLAY LD_LIBRARY_PATH
    exec ${pkgs.lib.getExe' mpv "mpv"} -- "$@"
  '';
in
pkgs.stdenv.mkDerivation {
  pname = "qq-video";
  version = pkgs.lib.removePrefix "v" source.version;
  inherit (source) src;

  # The upstream library also changes screen sharing, screenshots and
  # notifications. Keep only its video fallback and don't log file paths.
  postPatch = ''
    substituteInPlace src/qq-borderfix.c \
      --replace-fail 'border_check(o);' "" \
      --replace-fail 'overlay_check(o);' "" \
      --replace-fail 'overlay_check(t);' "" \
      --replace-fail 'notification_check(o);' "" \
      --replace-fail 'notification_check(t);' "" \
      --replace-fail 'LOG("opened video with the system player: %s", path);' "" \
      --replace-fail '"xdg-open"' '"${player}"'
  '';

  buildPhase = ''
    runHook preBuild
    $CC -O2 -fPIC -shared -Wl,-z,defs src/qq-borderfix.c -o libqq-video.so -lpthread -ldl
    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall
    install -Dm755 libqq-video.so "$out/lib/libqq-video.so"
    install -Dm644 LICENSE "$out/share/licenses/qq-video/LICENSE"
    runHook postInstall
  '';

  meta = {
    description = "Open local videos unsupported by QQ's Wayland player in mpv";
    homepage = "https://github.com/SHORiN-KiWATA/linuxqq-wayland-fix";
    license = pkgs.lib.licenses.mit;
    platforms = pkgs.lib.platforms.linux;
  };
}

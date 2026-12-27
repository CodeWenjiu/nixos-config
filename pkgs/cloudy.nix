{ pkgs, lib, source }:
let
  # Cloudy 和 MyGo 通过 dlopen 加载这些库，ELF 的 DT_NEEDED 里只有 glibc。
  libraryPath = with pkgs; lib.makeLibraryPath [
    glib
    gtk4
    gtk4-layer-shell
    cairo
    gdk-pixbuf
    pango
    harfbuzz
    fontconfig
    libx11
    vulkan-loader
    libpulseaudio
    alsa-lib
    libsecret
  ];
in
pkgs.stdenvNoCC.mkDerivation {
  pname = "cloudy";
  inherit (source) version src;

  nativeBuildInputs = with pkgs; [
    dpkg
    patchelf
    wrapGAppsHook4
  ];

  installPhase = ''
    runHook preInstall

    mkdir -p "$out/bin" "$out/lib"
    cp -r opt/cloudy "$out/lib/"
    patchelf --set-interpreter "${pkgs.stdenv.cc.bintools.dynamicLinker}" "$out/lib/cloudy/cloudy"
    ln -s ../lib/cloudy/cloudy "$out/bin/cloudy"
    cp -r usr/share "$out/"
    substituteInPlace "$out/share/applications/cloudy.desktop" \
      --replace-fail /opt/cloudy/cloudy "$out/bin/cloudy"

    runHook postInstall
  '';

  # 给这个 Go 二进制添加 RUNPATH 会把 .dynamic 移到只读段，导致启动时段错误。
  preFixup = ''
    gappsWrapperArgs+=(--prefix LD_LIBRARY_PATH : "${libraryPath}")
  '';

  meta = {
    description = "Third-party NetEase Cloud Music desktop client";
    homepage = "https://github.com/nya-owo/cloudy";
    license = lib.licenses.agpl3Only;
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
    mainProgram = "cloudy";
    platforms = [ "x86_64-linux" ];
  };
}

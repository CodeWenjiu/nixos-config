{ pkgs, source }:
pkgs.stdenvNoCC.mkDerivation {
  pname = "netodia";
  inherit (source) version src;

  # 二进制里记着 libasound / libdbus / libEGL / libGL / fontconfig /
  # wayland / xkbcommon / X11 系列;autoPatchelfHook 负责改写它们的
  # RPATH,buildInputs 决定它们指向哪里。
  nativeBuildInputs = [
    pkgs.autoPatchelfHook
    pkgs.makeWrapper
  ];

  buildInputs = with pkgs; [
    alsa-lib
    dbus
    fontconfig
    freetype
    libGL
    libx11
    libxcb
    libxcursor
    libxi
    libxkbcommon
    libxrender
    wayland
    stdenv.cc.cc.lib
  ];

  dontConfigure = true;
  dontBuild = true;

  # winit 把 X11 / Wayland 后端和 glutin 的 EGL/GL 都放在 dlopen 后面（这样
  # 一个二进制能同时跑两种会话），DT_NEEDED 里看不到它们，autoPatchelfHook
  # 也就无从改 RPATH。只能显式把库放进 LD_LIBRARY_PATH。
  postFixup = ''
    wrapProgram $out/bin/Netodia \
      --prefix LD_LIBRARY_PATH : ${
        pkgs.lib.makeLibraryPath [
          pkgs.libGL
          pkgs.wayland
          pkgs.libxkbcommon
          pkgs.libx11
          pkgs.libxcb
          pkgs.libxcursor
          pkgs.libxi
          pkgs.libxrender
          pkgs.fontconfig
          pkgs.freetype
        ]
      }
  '';

  installPhase = ''
    runHook preInstall

    # tarball 里的产物名是 `Netodia`;桌面文件的 Exec 写的是 `netodia`,
    # 所以两个名字都提供。
    install -Dm755 Netodia $out/bin/Netodia
    ln -s Netodia $out/bin/netodia

    install -Dm644 netodia.png \
      $out/share/icons/hicolor/256x256/apps/netodia.png

    # .desktop 不装进 $out：那会和应用自装的那份撞成两个图标。
    # 入口由 Home Manager 的 xdg.dataFile 提供。

    runHook postInstall
  '';

  meta = {
    description = "Third-party NetEase Cloud Music desktop client (Slint + Rust)";
    homepage = "https://github.com/HELPMEEADICE/Netodia";
    license = pkgs.lib.licenses.agpl3Plus;
    sourceProvenance = [ pkgs.lib.sourceTypes.binaryNativeCode ];
    mainProgram = "netodia";
    platforms = [ "x86_64-linux" ];
  };
}

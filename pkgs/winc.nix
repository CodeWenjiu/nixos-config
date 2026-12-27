{ pkgs, lib, source }:
pkgs.stdenvNoCC.mkDerivation {
  pname = "winc";
  inherit (source) version src;

  nativeBuildInputs = with pkgs; [ dpkg autoPatchelfHook ];
  buildInputs = [ pkgs.stdenv.cc.cc.lib ];
  # winit loads the Wayland and X11 backends at runtime.
  runtimeDependencies = with pkgs; [
    (lib.getLib fontconfig)
    wayland
    libxkbcommon
    libx11
    libxcb
    libxcursor
    libxi
    libxrandr
  ];

  installPhase = ''
    runHook preInstall
    # Winc looks for its terminal helper next to the editor executable.
    install -Dm755 usr/bin/winc usr/bin/winc-pty -t "$out/bin"
    cp -r usr/share "$out/"
    substituteInPlace "$out"/share/applications/winc*.desktop \
      --replace-fail 'Exec=winc' "Exec=$out/bin/winc"
    runHook postInstall
  '';

  meta = {
    description = "Lightweight desktop code editor built with Rust and CPUI";
    homepage = "https://github.com/DEEIX-AI/Winc";
    license = lib.licenses.gpl3Plus;
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
    mainProgram = "winc";
    platforms = [ "x86_64-linux" ];
  };
}

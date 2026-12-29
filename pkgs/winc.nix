{ pkgs, lib, source }:
let
  # Recheck IME wrapping, large image pastes and focus commands on the next release.
  usePatches = source.version == "0.4.0";
  editor = if usePatches then "${patched}/bin/winc" else "usr/bin/winc";
  patched = pkgs.rustPlatform.buildRustPackage {
    pname = "winc";
    inherit (source) version;
    src = pkgs.fetchurl {
      url = "https://github.com/DEEIX-AI/Winc/archive/refs/tags/v${source.version}.tar.gz";
      hash = "sha256-P400EGcJSoMi/cXim3kWTtifE5dA5TOuCPorA7Yyci8=";
    };
    # Enable JPEG encoding in the image crate already used by the clipboard.
    cargoPatches = [ ./winc-paste-images.patch ];
    cargoHash = "sha256-bXSZgR4M4/JgSFfWjcwvjB2nI0m07jTnVAos/gyLMtI=";
    patches = [ ./winc-ime.patch ./winc-focus.patch ];
    nativeBuildInputs = [ pkgs.pkg-config pkgs.dpkg ];
    buildInputs = [ pkgs.fontconfig pkgs.wayland ];
    cargoBuildFlags = [ "-p" "winc" ];
    doCheck = false;

    # Keep the release's checksums for Winc's on-demand remote servers.
    env.WINC_UPDATE_CHANNELS = "stable=https://winc.si/releases";
    preBuild = ''
      dpkg-deb -x ${source.src} "$TMPDIR/release"
      WINC_REMOTE_SERVERS=$(LC_ALL=C grep -aoE \
        'Linux-x86_64:[0-9]+:[0-9a-f]{64}( [A-Za-z0-9_-]+:[0-9]+:[0-9a-f]{64}){5}' \
        "$TMPDIR/release/usr/bin/winc")
      export WINC_REMOTE_SERVERS
    '';
  };
in
pkgs.stdenvNoCC.mkDerivation {
  pname = "winc";
  inherit (source) version src;
  passthru.supportsFocusCommands = usePatches;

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
    install -Dm755 ${editor} usr/bin/winc-pty -t "$out/bin"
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

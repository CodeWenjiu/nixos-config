{ pkgs, lib, source }:
let
  appId = "io.github.lgse.Strata";
  sandboxTools = with pkgs; [
    ffmpeg
    ffmpegthumbnailer
    imagemagick
    libraw
    squashfsTools
    coreutils
    fontconfig
    # Bundled plugins use the same isolated PATH as media previews.
    git
    openssl
    sqlite
  ];
in
# Use the upstream release instead of rebuilding the Rust / Rune workspace.
pkgs.stdenvNoCC.mkDerivation {
  pname = "strata";
  inherit (source) version src;

  nativeBuildInputs = with pkgs; [
    autoPatchelfHook
    wrapGAppsNoGuiHook
  ];
  buildInputs = with pkgs; [
    stdenv.cc.cc.lib
    glib
    gsettings-desktop-schemas
    libxkbcommon
    gdk-pixbuf
    librsvg
  ];
  # Rune loads the window, GPU and audio backends via dlopen.
  runtimeDependencies = with pkgs; [
    wayland
    vulkan-loader
    (lib.getLib fontconfig)
    libpulseaudio
    alsa-lib
    libx11
    libxcursor
    libxi
    libxrandr
    libxcb
  ];

  installPhase = ''
    runHook preInstall
    install -Dm755 strata "$out/bin/strata"
    mkdir -p "$out/share/strata"
    cp -r plugins "$out/share/strata/"
    # Strata gives explicit GUI choices in plugins.toml precedence over these
    # defaults. User-installed plugins with the same IDs keep their own grants.
    for plugin in strata.git-status strata.hex-inspector; do
      sed -i '1i default_enabled = true' "$out/share/strata/plugins/$plugin/manifest.toml"
    done
    install -Dm644 ${appId}.svg -t "$out/share/icons/hicolor/scalable/apps"
    install -Dm644 ${appId}.desktop -t "$out/share/applications"
    install -Dm644 ${appId}.FileManager1.service "$out/share/dbus-1/services/org.freedesktop.FileManager1.service"
    substituteInPlace "$out/share/applications/${appId}.desktop" \
      --replace-fail 'Exec=strata' "Exec=$out/bin/strata"
    substituteInPlace "$out/share/dbus-1/services/org.freedesktop.FileManager1.service" \
      --replace-fail /usr/bin/strata "$out/bin/strata"
    install -Dm644 portal/strata.portal -t "$out/share/xdg-desktop-portal/portals"
    substitute portal/org.freedesktop.impl.portal.desktop.strata.service.in \
      "$out/share/dbus-1/services/org.freedesktop.impl.portal.desktop.strata.service" \
      --replace-fail @STRATA_EXECUTABLE@ "$out/bin/strata"
    install -Dm644 LICENSE THIRD_PARTY_LICENSES.md UnRAR.txt -t "$out/share/licenses/strata"
    runHook postInstall
  '';

  # The release defaults to /usr inside its isolated helpers.
  preFixup = ''
    gappsWrapperArgs+=(
      --set STRATA_SANDBOX_ROOT /nix/store
      --set STRATA_SANDBOX_PATH ${lib.makeBinPath sandboxTools}
      --set STRATA_SANDBOX_PRLIMIT ${lib.getBin pkgs.util-linux}/bin/prlimit
      --set STRATA_SANDBOX_GDK_PIXBUF_MODULE_FILE ${pkgs.librsvg}/lib/gdk-pixbuf-2.0/2.10.0/loaders.cache
    )
  '';

  doInstallCheck = pkgs.stdenv.buildPlatform.canExecute pkgs.stdenv.hostPlatform;
  installCheckPhase = ''
    runHook preInstallCheck
    export HOME="$TMPDIR/strata-check"
    mkdir -p "$HOME"
    "$out/bin/strata" --check-plugin --load "$out"/share/strata/plugins/*
    runHook postInstallCheck
  '';

  meta = {
    homepage = "https://github.com/lgse/strata";
    license = [ lib.licenses.mit lib.licenses.unfreeRedistributable ];
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
    platforms = [ "x86_64-linux" ];
    mainProgram = "strata";
  };
}

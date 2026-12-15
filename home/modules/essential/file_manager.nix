{
  config,
  pkgs,
  lib,
  ...
}:
let
  version = "1.4.0";
  appId = "io.github.lgse.Strata";
  settingsPath = "${config.xdg.configHome}/strata/settings.toml";
  defaultSettings = pkgs.writeText "strata-settings.toml" ''
    tenxer_mode = true
    mode = "theme"
    theme = "noctalia"
  '';
  previewTools = with pkgs; [
    ffmpeg
    ffmpegthumbnailer
    imagemagick
    libraw
    squashfsTools
    coreutils
    fontconfig
  ];

  # Use the upstream release instead of rebuilding the Rust / Rune workspace.
  strata = pkgs.stdenvNoCC.mkDerivation {
    pname = "strata";
    inherit version;
    src = pkgs.fetchurl {
      url = "https://github.com/lgse/strata/releases/download/v${version}/strata-${version}-x86_64-unknown-linux-gnu.tar.gz";
      hash = "sha256-OQrKYsm3iwLgoATaQUMVTIAvfAYipHeQBMYP2WnNLqI=";
    };

    nativeBuildInputs = with pkgs; [
      autoPatchelfHook
      wrapGAppsNoGuiHook
    ];
    buildInputs = with pkgs; [
      stdenv.cc.cc.lib
      glib
      gsettings-desktop-schemas
      libxkbcommon
      pango
      poppler
      cairo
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
      install -Dm644 ${appId}.svg -t "$out/share/icons/hicolor/scalable/apps"
      install -Dm644 ${appId}.desktop -t "$out/share/applications"
      install -Dm644 ${appId}.FileManager1.service "$out/share/dbus-1/services/org.freedesktop.FileManager1.service"
      substituteInPlace "$out/share/applications/${appId}.desktop" \
        --replace-fail 'Exec=strata' "Exec=$out/bin/strata"
      substituteInPlace "$out/share/dbus-1/services/org.freedesktop.FileManager1.service" \
        --replace-fail /usr/bin/strata "$out/bin/strata"
      install -Dm644 LICENSE THIRD_PARTY_LICENSES.md UnRAR.txt -t "$out/share/licenses/strata"
      runHook postInstall
    '';

    # The release defaults to /usr inside its isolated media preview helpers.
    preFixup = ''
      gappsWrapperArgs+=(
        --set STRATA_SANDBOX_ROOT /nix/store
        --set STRATA_SANDBOX_PATH ${lib.makeBinPath previewTools}
        --set STRATA_SANDBOX_PRLIMIT ${lib.getBin pkgs.util-linux}/bin/prlimit
        --set STRATA_SANDBOX_GDK_PIXBUF_MODULE_FILE ${pkgs.librsvg}/lib/gdk-pixbuf-2.0/2.10.0/loaders.cache
      )
    '';

    meta = {
      homepage = "https://github.com/lgse/strata";
      license = [ lib.licenses.mit lib.licenses.unfreeRedistributable ];
      sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
      platforms = [ "x86_64-linux" ];
      mainProgram = "strata";
    };
  };
in
{
  home.packages = [ strata ];

  # Strata rewrites its preferences; seed a writable file rather than a store symlink.
  home.activation.strataSettings = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    if [ ! -e "${settingsPath}" ] && [ ! -L "${settingsPath}" ]; then
      run install -Dm600 ${defaultSettings} "${settingsPath}"
    fi
  '';

  xdg.mimeApps.defaultApplications = {
    "inode/directory" = "${appId}.desktop";
    "x-scheme-handler/trash" = "${appId}.desktop";
  };
}

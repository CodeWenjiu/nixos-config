{
  lib,
  stdenvNoCC,
  source,
  stdlibSource,
  kicad-small,
  makeWrapper,
  zstd,
}:
assert lib.assertMsg (source.version == stdlibSource.version) "Zener compiler and stdlib versions differ";
stdenvNoCC.mkDerivation {
  pname = "zener";
  inherit (source) version;
  dontUnpack = true;
  nativeBuildInputs = [
    makeWrapper
    zstd
  ];

  # Bypass the auto-updating launcher. pcbc finds lib/std next to its real executable.
  installPhase = ''
    runHook preInstall
    mkdir -p "$out/bin" "$out/libexec/zener/lib/std"
    zstd -dc ${source.src} > "$out/libexec/zener/pcbc"
    chmod +x "$out/libexec/zener/pcbc"
    tar --zstd -xf ${stdlibSource.src} -C "$out/libexec/zener/lib/std"
    # pcbc defaults to /usr/bin for the GUI editors instead of searching PATH.
    makeWrapper "$out/libexec/zener/pcbc" "$out/bin/pcb" \
      --set-default KICAD_PCBNEW ${kicad-small}/bin/pcbnew \
      --set-default KICAD_EESCHEMA ${kicad-small}/bin/eeschema \
      --set-default KICAD_MANAGER ${kicad-small}/bin/kicad \
      --set-default KICAD_CLI ${kicad-small}/bin/kicad-cli
    runHook postInstall
  '';

  meta = {
    description = "Zener circuit compiler and KiCad layout tools";
    homepage = "https://github.com/diodeinc/pcb";
    license = lib.licenses.mit;
    mainProgram = "pcb";
    platforms = [ "x86_64-linux" ];
  };
}

{ pkgs, lib, source }:
pkgs.stdenvNoCC.mkDerivation {
  pname = "carillon";
  inherit (source) version src;
  sourceRoot = ".";

  nativeBuildInputs = [ pkgs.installShellFiles ];
  installPhase = ''
    runHook preInstall
    install -Dm755 carillon "$out/bin/carillon"
    installManPage share/man/*.1.gz
    installShellCompletion share/completions/{carillon.bash,carillon.fish,_carillon}
    cp -r share/{doc,schemas} "$out/share/"
    runHook postInstall
  '';

  meta = {
    description = "Watch mailboxes and fire hooks on changes";
    homepage = "https://github.com/pimalaya/carillon";
    license = [ lib.licenses.mit lib.licenses.asl20 ];
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
    platforms = [ "x86_64-linux" ];
    mainProgram = "carillon";
  };
}

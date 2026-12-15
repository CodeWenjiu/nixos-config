{ pkgs, source }:
pkgs.rustPlatform.buildRustPackage {
  pname = "niri-zoom";
  version = "0.1.0-unstable-${source.date}";
  inherit (source) src;
  cargoLock = source.cargoLock."Cargo.lock";

  meta = {
    description = "External Ctrl+scroll magnifier/zoom overlay for niri";
    homepage = "https://github.com/Ahmedhossamdev/niri-zoom";
    license = pkgs.lib.licenses.mit;
    mainProgram = "niri-zoomd";
    platforms = pkgs.lib.platforms.linux;
  };
}

{ pkgs, source }:
pkgs.rustPlatform.buildRustPackage {
  pname = "qq-wayland-clipboard";
  version = "0.1.0-unstable-${source.date}";
  inherit (source) src;
  cargoLock = source.cargoLock."Cargo.lock";

  nativeBuildInputs = [ pkgs.makeWrapper ];
  postFixup = ''
    wrapProgram "$out/bin/qq-wayland-clipboard" \
      --prefix PATH : ${pkgs.lib.makeBinPath [ pkgs.xorg-server ]}
  '';

  meta = {
    description = "Bridge Linux QQ's private X11 clipboard to Wayland";
    homepage = "https://github.com/w568w/qq-wayland-clipboard";
    license = pkgs.lib.licenses.gpl3Plus;
    mainProgram = "qq-wayland-clipboard";
    platforms = pkgs.lib.platforms.linux;
  };
}

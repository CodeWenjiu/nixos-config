{ pkgs, lib, source }:
pkgs.stdenvNoCC.mkDerivation {
  pname = "nianmono";
  inherit (source) version src;

  # The release archive includes the real italics missing from the v1.000 tag.
  nativeBuildInputs = [ pkgs.unzip pkgs.installFonts ];
  postInstall = ''
    install -Dm644 LICENSE "$out/share/licenses/nianmono/LICENSE"
  '';

  meta = {
    description = "Dual-width typeface for Chinese and Latin text";
    homepage = "https://github.com/Euphrosina/NianMono";
    license = lib.licenses.ofl;
    platforms = lib.platforms.all;
  };
}

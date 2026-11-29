# Linux 7.3 for MT6895 / xaga, built from the MT6895-Mainline fork.
#
# The fork carries downstream drivers that mainline lacks (mediatek_v2 display,
# Gen4m WiFi, Panthor GPUEB, camera ISP, VCP, ...), so there is no upstream
# nixpkgs kernel to reuse. The build recipe follows the port's CI:
#   - arm64 defconfig + arch/arm64/configs/xaga.config
#   - Image + mt6895-xiaomi-xaga.dtb
#
# The fragment is appended to the defconfig in postPatch rather than passed as
# extraConfig: generateConfig.pl ignores comment lines, but lines such as
# "# CONFIG_MTK_MMSYS is not set" are meaningful to Kconfig. Appending keeps
# merge_config.sh's last-one-wins behavior.
{
  lib,
  buildLinux,
  fetchFromGitHub,
  ...
}:
let
  rev = "c2cae7e902b50153787bf9ee03cfe4c3729404cb";
in
buildLinux {
  pname = "linux-mt6895";
  version = "7.3.6";

  src = fetchFromGitHub {
    owner = "MT6895-Mainline";
    repo = "linux";
    inherit rev;
    hash = "sha256-xuw511UBDxBvokTOBpqr2nrkMxSk037w3C1dbAgMxJ8=";
  };

  postPatch = ''
    cat ${./xaga.config} >> arch/arm64/configs/defconfig
  '';

  # generic.nix decides whether to provide the Rust toolchain from
  # structuredExtraConfig alone, so mirror RUST=y from xaga.config here.
  structuredExtraConfig = {
    RUST = lib.kernel.yes;
  };

  extraMeta = {
    description = "Linux 7.3 with MT6895 / xaga support (MT6895-Mainline)";
    homepage = "https://github.com/MT6895-Mainline/linux";
    license = lib.licenses.gpl2Only;
    platforms = [ "aarch64-linux" ];
  };
}

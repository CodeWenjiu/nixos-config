# Minimal xaga (MT6895) initramfs from MT6895-Mainline/initramfs.
#
# This is the first-stage init used by the port: it mounts userdata
# (/dev/sdc86), invalidates the expdb ipanic header, copies WiFi/BT NVRAM from
# nvdata and mirrors firmware to the rootfs, and provides volume-key ADB /
# init2nd recovery. NixOS stage-1 does not do any of that, so boot.img keeps
# using this external initramfs.
{
  lib,
  stdenv,
  fetchFromGitHub,
  cpio,
  lz4,
}:
stdenv.mkDerivation {
  pname = "xaga-initramfs";
  version = "unstable-2026-11-04";

  src = fetchFromGitHub {
    owner = "MT6895-Mainline";
    repo = "initramfs";
    rev = "a9002eecabd50c433a0b17e0c74738d01191613e";
    hash = "sha256-VNMJc1B1VVMeXobRyRlpTlHgIleiLHk9sceDzhxGDWc=";
  };

  nativeBuildInputs = [
    cpio
    lz4
  ];

  # The Makefile defaults CROSS to aarch64-linux-gnu-; use the toolchain of the
  # package set so this also works under pkgsCross.
  buildPhase = ''
    runHook preBuild
    make CC=${stdenv.cc.targetPrefix}gcc
    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall
    install -Dm644 initramfs.cpio.lz4 $out/initramfs.cpio.lz4
    runHook postInstall
  '';

  meta = {
    description = "Minimal xaga (MT6895) first-stage initramfs";
    homepage = "https://github.com/MT6895-Mainline/initramfs";
    license = lib.licenses.gpl2Only;
    platforms = [ "aarch64-linux" ];
  };
}

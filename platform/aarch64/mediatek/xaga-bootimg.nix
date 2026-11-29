# Android boot.img for xaga, following the port's CI recipe.
#
# The kernel is the uncompressed arm64 Image; mkbootimg compresses it with
# gzip. The same offsets/header version as linux-aarch64/xaga-mt6895-mainline-build
# are used, and no --dtb is passed: the matching LK loads the DTB from the
# vendor_boot/dtbo side, exactly like the CI-produced boot.img.
{
  lib,
  stdenv,
  gzip,
  mkbootimg-osm0sis,
  kernel,
  initramfs,
}:
stdenv.mkDerivation {
  pname = "xaga-bootimg";
  inherit (kernel) version;

  dontUnpack = true;

  nativeBuildInputs = [
    gzip
    mkbootimg-osm0sis
  ];

  buildPhase = ''
    runHook preBuild
    gzip -n -9 -c ${kernel}/Image > Image.gz

    mkbootimg \
      --kernel Image.gz \
      --ramdisk ${initramfs}/initramfs.cpio.lz4 \
      --base 0x3fff8000 \
      --kernel_offset 0x8000 \
      --pagesize 4096 \
      --ramdisk_offset 0x26f08000 \
      --tags_offset 0x07c88000 \
      --dtb_offset 0x07c88000 \
      --header_version 4 \
      --os_version 16.0.0 \
      --os_patch_level 2026-08 \
      -o boot.img
    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall
    install -Dm644 boot.img $out/boot.img
    install -Dm644 Image.gz $out/Image.gz
    runHook postInstall
  '';

  meta = {
    description = "Android boot image for xaga (MT6895)";
    homepage = "https://github.com/MT6895-Mainline/linux";
    license = lib.licenses.gpl2Only;
    platforms = lib.platforms.linux;
  };
}

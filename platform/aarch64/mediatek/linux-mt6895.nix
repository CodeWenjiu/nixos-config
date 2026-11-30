# Linux 7.3 for MT6895 / xaga, built from the MT6895-Mainline fork.
#
# The fork carries downstream drivers that mainline lacks (mediatek_v2 display,
# Gen4m WiFi, Panthor GPUEB, camera ISP, VCP, ...), so there is no upstream
# nixpkgs kernel to reuse. The config is generated exactly like the port's CI:
#
#   scripts/kconfig/merge_config.sh arch/arm64/configs/defconfig \
#     arch/arm64/configs/xaga.config
#   make ARCH=arm64 olddefconfig
#
# and then handed to linuxManualConfig. generic.nix's common-config.nix is
# intentionally not used: it enables modules and options that this downstream
# tree does not support, and generateConfig.pl would drop the fragment's
# "# CONFIG_X is not set" lines.
{
  lib,
  pkgs,
  ...
}:
let
  version = "7.3.6";

  src = pkgs.fetchFromGitHub {
    owner = "MT6895-Mainline";
    repo = "linux";
    rev = "c2cae7e902b50153787bf9ee03cfe4c3729404cb";
    hash = "sha256-xuw511UBDxBvokTOBpqr2nrkMxSk037w3C1dbAgMxJ8=";
  };

  configfile = pkgs.stdenvNoCC.mkDerivation {
    name = "xaga-config-${version}";
    inherit src;

    depsBuildBuild = with pkgs.buildPackages; [
      stdenv.cc
      bison
      flex
    ];
    nativeBuildInputs = with pkgs.buildPackages; [
      perl
      bc
      pkg-config
    ];

    postPatch = ''
      patchShebangs scripts/
    '';

    buildPhase = ''
      runHook preBuild
      export ARCH=arm64
      export HOSTCC=${pkgs.buildPackages.stdenv.cc.targetPrefix}gcc

      scripts/kconfig/merge_config.sh \
        arch/arm64/configs/defconfig \
        ${./xaga.config} \
        ${./nixos.config}

      make ARCH=arm64 HOSTCC="$HOSTCC" olddefconfig
      runHook postBuild
    '';

    installPhase = ''
      runHook preInstall
      install -Dm644 .config $out
      runHook postInstall
    '';
  };
in
(pkgs.linuxManualConfig.override {
  # The downstream tree is built with LLVM=1 upstream; GCC rejects the
  # mediatek_v2 floating-point code under -mgeneral-regs-only.
  stdenv = pkgs.llvmPackages.stdenv;
}) {
  pname = "linux-mt6895";
  inherit version src configfile;
  modDirVersion = version;

  # build.nix uses this set for isModular/withRust. The real config comes from
  # configfile; CONFIG_MODULES=n also disables the module build.
  config = {
    CONFIG_MODULES = "n";
    CONFIG_FW_LOADER = "y";
    CONFIG_RUST = "n";
  };

  target = "Image";

  # The port's CI only builds Image; xaga's device tree comes from the
  # vendor_boot/dtbo partition, so the kernel package needs no dtbs.
  buildDTBs = false;

  # The downstream tree hard-codes -Werror in several Kbuild files; relax
  # them for bring-up instead of patching individual drivers. See
  # relax-werror.patch.
  kernelPatches = [
    {
      name = "xaga-relax-werror";
      patch = ./relax-werror.patch;
    }
  ];
  extraMakeFlags = [ "KCFLAGS=-Wno-error" ];

  extraMeta = {
    description = "Linux 7.3 with MT6895 / xaga support (MT6895-Mainline)";
    homepage = "https://github.com/MT6895-Mainline/linux";
    license = lib.licenses.gpl2Only;
    platforms = [ "aarch64-linux" ];
  };
}

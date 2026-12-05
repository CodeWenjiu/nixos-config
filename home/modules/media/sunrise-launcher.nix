{ pkgs, lib, ... }:
let
  version = "1.4.0";

  src = pkgs.fetchurl {
    url = "https://github.com/sunrise-org/sunrise-launcher/releases/download/v${version}/sunrise-launcher-linux-x86_64.AppImage";
    # 对应上游 release 的 SHA256SUMS。
    hash = "sha256-mi8xq10re/yySsHjiY4P+VwuVQ3JgRNSUXaZJ4CiO24=";
  };

  extracted = pkgs.appimageTools.extract {
    pname = "sunrise-launcher";
    inherit version src;
  };

  # 为什么用官方 AppImage 而不是从源码构建：
  #
  # Microsoft 登录用的 Azure client ID 在编译期通过 option_env! 烤进二进制，
  # release 构建从仓库变量 SUNRISE_MSA_CLIENT_ID 注入
  # (docs/microsoft-account.md)。docs/forking.md 明确禁止派生构建使用
  # Sunrise 的 client ID，所以自己编译出来的 launcher 没有登录能力。
  # 直接用官方 CI 产出的二进制，附带好处是不用每次更新都重编。
  launcher = pkgs.appimageTools.wrapAppImage {
    pname = "sunrise-launcher";
    inherit version src;
    contents = extracted;

    # 与上游 flake 的 targetPkgs 对齐：窗口/图形/Vulkan、音频、字体，
    # 以及 native mod 本地编译需要的 gcc + glibc 头文件。
    extraPkgs =
      p: with p; [
        vulkan-loader
        libglvnd
        wayland
        libxkbcommon
        libx11
        libxcb
        libxcursor
        libxext
        libxi
        libxrandr
        libxrender
        libxxf86vm

        udev
        udev.dev
        alsa-lib
        alsa-lib.dev

        fontconfig
        freetype
        dbus
        xdg-utils # 登录时用 xdg-open 打开浏览器
        procps

        zlib
        libxtst
        gamemode

        gcc
        glibc.dev
        pkg-config
      ];

    # 二进制在 /nix/store 里是只读的，自我更新必然失败，直接关掉。
    # 游戏本体和版本仍由 launcher 自己下载更新。
    profile = ''
      export SUNRISE_LAUNCHER_NO_SELF_UPDATE=1
      export PKG_CONFIG_PATH="/usr/lib/pkgconfig:/usr/share/pkgconfig:''${PKG_CONFIG_PATH:-}"
    '';

    extraInstallCommands = ''
      install -Dm444 ${extracted}/net.playsunrise.launcher.desktop -t $out/share/applications
      install -Dm444 ${extracted}/sunrise.png -t $out/share/icons/hicolor/512x512/apps
    '';

    meta = {
      description = "Launcher for Sunrise, Minecraft: Java Edition rewritten in Rust";
      homepage = "https://playsunrise.net";
      # PolyForm Shield 1.0.0，nixpkgs 没有对应条目。
      license = lib.licenses.unfree;
      sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
      platforms = [ "x86_64-linux" ];
      mainProgram = "sunrise-launcher";
    };
  };
in
{
  home.packages = [ launcher ];
}

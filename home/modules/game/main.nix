# 游戏相关的用户侧内容：CLI 工具和会话环境变量。
# Steam、图形栈、内核模块、gamemoded 守护进程那些必须留在系统层
# （modules/game.nix），这里只放用户 profile 能承担的部分。
{ pkgs, config, ... }:
{
  # gamemoderun 由 programs.gamemode 通过 systemPackages 提供，不用重复装。
  home.packages = with pkgs; [
    gamescope
    steam-run
    protontricks
    winetricks
    lutris
    mangohud
    mesa-demos
    vulkan-tools
    intel-gpu-tools
    libva-utils # provides vainfo command for debugging
    vdpauinfo

    protonplus

    android-tools
    qtscrcpy
  ];

  # 这些只影响用户会话里启动的 Steam / 游戏，放系统层是多余的。
  home.sessionVariables = {
    # Intel Arc optimizations
    INTEL_MEDIA_RUNTIME = "ONEVPL";
    LIBVA_DRIVER_NAME = "iHD";
    VDPAU_DRIVER = "va_gl";

    # Vulkan optimizations（/run/opengl-driver 由系统图形栈提供）
    VK_ICD_FILENAMES = "/run/opengl-driver/share/vulkan/icd.d/intel_icd.x86_64.json";

    # Steam optimizations
    STEAM_EXTRA_COMPAT_TOOLS_PATHS = "${config.home.homeDirectory}/.steam/root/compatibilitytools.d";

    # Gaming performance
    __GL_THREADED_OPTIMIZATIONS = "1";
    __GL_SHADER_DISK_CACHE = "1";
    __GL_SHADER_DISK_CACHE_SKIP_CLEANUP = "1";
  };
}

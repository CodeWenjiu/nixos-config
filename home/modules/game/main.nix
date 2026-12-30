# 游戏相关的用户侧内容：CLI 工具和会话环境变量。
# Steam、图形栈、内核模块、gamemoded 守护进程那些必须留在系统层
# （nixos/services/gaming.nix），这里只放用户 profile 能承担的部分。
{ pkgs, config, inputs, ... }:
{
  # NixOS 的 Steam 和 GameMode 模块提供 gamescope、steam-run 和 gamemoderun。
  home.packages = with pkgs; [
    inputs.endfield-remote.packages.${pkgs.stdenv.hostPlatform.system}.default
    protontricks
    lutris
    mangohud
    mesa-demos
    vulkan-tools
    libva-utils # provides vainfo command for debugging
    vdpauinfo

    protonplus

    android-tools
  ];

  # Intel 的 LIBVA/Vulkan 变量在 home/platform/x86/intel.nix。
  home.sessionVariables = {
    # Steam optimizations
    STEAM_EXTRA_COMPAT_TOOLS_PATHS = "${config.home.homeDirectory}/.steam/root/compatibilitytools.d";

    # Gaming performance
    __GL_THREADED_OPTIMIZATIONS = "1";
    __GL_SHADER_DISK_CACHE = "1";
    __GL_SHADER_DISK_CACHE_SKIP_CLEANUP = "1";
  };
}

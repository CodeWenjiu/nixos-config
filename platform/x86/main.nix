# 平台层：arch 维度。只放"在 x86_64 上才成立"的系统配置。
#
# 平台树约定（hosts/<host>/default.nix 里按需 import）：
#
#   platform/<arch>/main.nix     ← 该 arch 的公共部分
#   platform/<arch>/<vendor>.nix ← 该 arch 下的 vendor 专有部分
#
#   platform/x86/main.nix    ← 32 位图形栈 / 32 位 ALSA（这里）
#   platform/x86/intel.nix   ← Intel GPU、bolt
#   platform/aarch64/...     ← 以后：树莓派/手机这类 arm64 主机
#
# 目录名 `x86` 对应 hostPlatform 的 x86_64。如果以后想按
# pkgs.stdenv.hostPlatform.parsed.cpu.name 自动选目录，需要改回 `x86_64`。
#
# 先选 arch 再谈 vendor；功能（Steam、游戏、桌面）不放这里，它们在 modules/。
{ ... }:
{
  # Steam / Wine / 部分 Electron 应用需要 32 位用户态。
  hardware.graphics.enable32Bit = true;

  # 32 位 ALSA 兼容层，同上（原先在 basic/desktop.nix）。
  services.pipewire.alsa.support32Bit = true;
}

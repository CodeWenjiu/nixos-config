# MediaTek 平台层（当前目标：MT6895 / xaga）。
#
# 计划放这些“换了厂商就不成立”的内容：
#   - MT6895-Mainline 的 kernelPackage（7.3-mt6895-xiaomi-xaga）
#   - xaga DTB、boot.img 打包（mkbootimg）
#   - vendor firmware 与 nvdata 挂载/复制
#   - ALSA UCM (mt6895-mt6368) 与 xaga-mic-switch
# 内核和启动链验证通过前保持为空，不引入无法求值或构建的依赖。
{ ... }:
{
}

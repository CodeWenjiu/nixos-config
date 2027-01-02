# wenjiu 的 NixOS 配置

这台笔记本使用 Niri、Noctalia 和 Nushell。Home Manager 作为 NixOS 模块随系统一起构建、激活。

## 从哪里改

| 目的 | 入口 |
| --- | --- |
| 依赖版本、导出的主机、软件包与检查 | `flake.nix`、`flake.lock` |
| 笔记本启用哪些功能、用户及硬件 | `hosts/wenjiu/default.nix` |
| Nix、系统权限与引导 | `nixos/main.nix`、`nixos/core/` |
| 驱动、开发板和调试器 | `nixos/hardware/` |
| 登录、字体、音频和 Portal | `nixos/desktop/` |
| 网络服务和游戏 | `nixos/services/` |
| 用户程序、快捷键、主题 | `home/main.nix`、`home/modules/`、`home/desktop/` |
| 自维护的软件包与补丁 | `pkgs/` |
| 临时样例和回归测试 | `checks/` |

主机通过 `imports` 选择功能。Intel 的系统驱动和用户环境变量都由主机选入。`/mnt/data` 使用 `nofail`，挂载成功后才初始化游戏目录。复制到其他机器时，从自己的 `hardware-configuration.nix` 开始，检查引导方式、显卡、数据盘、用户名和服务，再在 `flake.nix` 注册主机。已有安装的两个 `stateVersion` 保留初始值。

## 验证与切换

在仓库根目录运行以下命令。新文件先用 `git add -N <路径>` 让 Git Flake 能读到。

```nushell
nix flake check --no-build
nix flake check
nixos-rebuild build --no-link --flake .#wenjiu
```

`nix flake check` 会构建系统，并离线检查更新分组、Firefox 键位、邮件配置与收件箱、Mihomo 规则和控制面板、Noctalia 设置迁移、Winc 插件授权和通知。单独检查可运行 `nix build --no-link .#checks.x86_64-linux.firefox-keys`，或将末尾的 `firefox-keys` 换成 `sysup`、`mail`、`mail-action`、`mail-panel`、`mihomo`、`mihomo-panel`、`noctalia-settings`、`winc-agent`、`winc-notifications`。

桌面或登录配置调整后，先确认本地密码可用，保存工作，再临时激活。`test` 会实际切换服务并运行 Home Manager，应用写入的个人文件不会随系统回滚。

```nushell
sudo nixos-rebuild test --flake .#wenjiu
sudo nixos-rebuild switch --flake .#wenjiu
```

重新登录后检查用户组、TTY 密码登录、开发板烧录和桌面快捷键。指纹管理用 `just fprint-list`、`just fprint right-index-finger`。

## 嵌入式与 FPGA

串口使用 `dialout`。USB 调试器、下载器和部分 HID 探针由 `nixos/hardware/embedded.nix` 按设备 ID 匹配，logind 将访问权授予当前活动的本地会话。无需为烧录加入 `disk` 或授予所有 USB 设备访问权。SSH 和后台任务没有本地会话的动态授权。

接入新硬件时，在运行模式和 Bootloader 模式下分别运行 `lsusb`。例如 `0403:6014` 表示厂商 `0403`、产品 `6014`。已有厂商可以在 `idProduct` 中用 `|` 追加产品 ID，新厂商在 `LABEL="embedded_end"` 前增加一行。

```udev
ATTR{idVendor}=="1234", ATTR{idProduct}=="abcd", TAG+="uaccess"
```

激活后重新插拔设备。用 `lsusb` 确认总线和设备号，再用 `getfacl /dev/bus/usb/001/002` 检查对应节点的权限。使用 `hidraw` 的探针还需要匹配它的 HID 节点，示例见模块中的 CMSIS-DAP 规则。

## 桌面与编辑器

- 登录 Niri 桌面时自动启动 QQ 和微信。要取消其中一个应用的自启，删除 [config.kdl](home/desktop/niri/config.kdl) 中对应的 `spawn-at-startup` 行。
- Wayland 下，[qq-wayland-clipboard](https://github.com/w568w/qq-wayland-clipboard) 随 QQ 启停。QQ 窗口仍使用原生 Wayland，独立的 Xvfb 接收 QQ 通过 X11 复制的内容，桥接程序会将误标为 PNG 的图片转成真正的 PNG。首次应用后从托盘完全退出 QQ 再打开。微信继续使用 `wechat-clipboard` 服务。
- 微信的聊天视频由内置 VLC 播放，启动器让它优先加载配套的 FFmpeg。QQ 在 Wayland 下使用 [linuxqq-wayland-fix](https://github.com/SHORiN-KiWATA/linuxqq-wayland-fix) 的视频处理部分。打开「视频播放器」时，普通 H.264 仍在 QQ 里播放，已下载的 HEVC 等不兼容视频交给 mpv。没有本地文件的在线预览仍由 QQ 处理。排查时可以先从托盘退出 QQ，再用 `with-env { QQ_WAYLAND_FIX_VIDEO_PLAYER: "qq" } { qq }` 暂时关闭分流。
- Firefox 用 `Alt+Shift+L` 聚焦地址栏并全选网址，替换 `Alt+D`，保留 `Ctrl+L`。`Alt+Shift+C` 复制当前页网址，`Alt+Shift+U` 恢复当前窗口最近关闭的标签，`Ctrl+Shift+T` 仍按全局顺序恢复。通过 [vi-tabs](https://addons.mozilla.org/firefox/addon/vi-tabs/) 用 `Alt+Shift+J/K` 循环切换至下一个或上一个标签页。扩展还提供 `Alt+G` 跳到末页、`Alt+Shift+G` 跳到首页、`Alt+Shift+1–9` 移动标签页。
- 更改键位后，先完全退出 Firefox，再重建系统。Home Manager 将快捷键合并到 `customKeys.json` 和 `extension-settings.json`，首次改写已有文件前在同目录备份为 `*.before-nix`。
- `Mod+F` 打开 Strata。安装包自带的 Git 状态和十六进制查看器默认开启，已有插件开关优先。在「设置 → 插件」中可以切换这两项或启用 SQLite、字体和证书预览。
- RSCode 使用上游预编译包，运行 `rscode .` 打开当前目录。`sysup-extra` 会更新它，也可以单独运行 `nix flake update rscode`。主机上的 `vscode-server` 仅为 Remote-SSH 连接提供兼容支持。
- `home/modules/develop/editor/rscode/` 复用 Winc 的编辑器、终端和快捷键设置。用 `Alt+H/J/K` 聚焦文件树、终端和当前编辑器，`Alt+方向键` 切换分栏，`Alt+Shift+F` 手动格式化。RSCode 没有 Winc 的 Agent 面板，因此保留 `Alt+L` 给其他用途。
- Home Manager 激活时合并 `~/.rscode/User/{settings,keybindings}.json` 和 `~/.rscode/argv.json`，首次改写已有文件前保留 `.before-nix`。受管设置以 Nix 为准，个人快捷键排在最后。缺少的扩展从本地 VSIX 安装，已有版本交给 RSCode 更新。激活时还会为当前简体中文包补齐 `languagepacks.json` 索引，供首次启动读取。
- `home/desktop/niri/config.kdl` 管理快捷键。单独按下左右任一 Mod 键并在 250 毫秒内松开时，keyd 发出 `F19`，由 Niri 切换 Noctalia 控制中心。按住满 250 毫秒或使用组合键时不触发。可在 `nixos/desktop/niri.nix` 调整 `overload_tap_timeout`。
- `Mod+Ctrl+K` 向上移动平铺窗口，`Mod+Ctrl+J` 向下移动。优先在同列内换位，到达列边界后移入相邻工作区。顶部和底部各保留一个空工作区，方便移出窗口后按反方向键合回原工作区。要移动整个工作区，按 `Mod+Ctrl+Shift+J/K`。
- `Mod+A` 打开开始菜单，可固定应用，按 `Ctrl+Tab` 和 `Ctrl+Shift+Tab` 切换分类。Noctalia 由 systemd 用户服务随 Niri 启动。切换时保留已在运行的旧实例，下次登录后用 `systemctl --user status noctalia` 查看服务。由启动器打开的应用独立运行。
- `home/desktop/noctalia/config.toml` 提供默认值。激活时，Home Manager 从 GUI 覆盖文件中移除 `bar.main` 的 `start`、`end`、`layer`、`font_family` 和 `shell.font_family`，并清理旧版两个未配置的插件占位。首次改动前备份到同目录的 `settings.toml.before-nix`。其余 GUI 设置保留。用 `noctalia config export --credentials omit` 查看合并结果。
- Noctalia 从 `home/desktop/noctalia/strata.toml` 和 `winc.json` 生成 Strata 和 Winc 的主题。RSCode 通过 `rscode/theme.nu` 复用 Winc 的配色。激活时会从已有的 GUI 模板列表移除旧的 `zed`、`vscode` 和 `cava` 项，保留其他选择。

### Mihomo 控制面板

左键点击 Noctalia 栏上的猫头，或运行 `noctalia msg panel-toggle wenjiu/mihomo-status:control` 打开[控制面板](home/desktop/noctalia/plugins/mihomo-status)。右键切换 TUN，中键切换规则和直连。Niri 的 `Mod+Ctrl+T` 和 `Mod+Ctrl+P` 分别对应这两个操作。

猫头实心表示 TUN 开启，描边表示关闭。斜眼代表规则模式，星星眼代表全局，闭眼代表直连。圆眼表示模式未知，红色叉眼表示无法连接 Mihomo。

- 面板通过本机 `127.0.0.1:9091` 控制 Mihomo。顶部显示实时流量，可切换规则、全局、直连和 TUN。猫头加载时查询一次状态，快捷键、面板操作、服务启停和订阅重载会触发刷新。面板关闭后没有定时请求。
- 其他客户端直接修改运行时配置后，将鼠标移到猫头上或打开面板即可同步。脚本也可以运行 `noctalia msg plugin wenjiu/mihomo-status:status all refresh` 主动刷新。
- 点击标题栏的电源图标可启动、停止或重启 `mihomo.service`。停止和重启都要再次确认，可能中断当前代理和 TUN 连接。操作沿用系统已有的 sudo 授权，不改变开机自启设置。
- 「节点」可选策略组、搜索和切换节点。点击右侧延迟或「整组测速」才会让 Mihomo 通过对应节点测试到 `https://www.gstatic.com/generate_204` 的延迟。
- 「订阅」支持应用、单项更新和全部更新。点击「管理订阅」打开 ClashTUI，按 `2` 进入文件页，`i` 导入，`e` 编辑本地文件，`dd` 删除。更换订阅地址时用原名重新导入会覆盖原订阅。
- 「规则」按域名、类型或策略搜索，按回车查询，每页显示 40 条。点击「禁用」或「启用」再确认，仅影响运行中的规则，重载配置或重启后重置。[由系统注入的直连规则](nixos/services/mihomo-rules.json)在面板中只读。
- 「连接」支持按主机、进程、策略或规则搜索全部连接，显示最近的 80 条匹配项。断开单条连接需要再次确认。「日志」仅在查看时接收，最多保留最近 80 条，离开该页即清空。

## 更新系统和本地软件包

Endfield Remote（云终末地）由 Home Manager 安装，使用项目自带的 flake。运行 `endfield-remote` 启动，`endfield-remote --diagnose` 打开离线输入检测。推送新版本后，用 `nix flake update endfield-remote` 单独更新，或随 `sysup-extra` 一起更新。

在仓库根目录运行 `sysup` 即可更新全部 Flake 输入和 nvfetcher 软件源。各命令也可以单独使用。

```nushell
sysup                     # 等同 sysup-all，先 nix flake update，再 sysup-pkgs
sysup-core                # nixpkgs、Home Manager、Niri、Noctalia
sysup-extra               # 其余输入，包括 nixpkgs-lazy、Rigili 和 WowType
sysup-pkgs                # pkgs/nvfetcher.toml 中的全部软件源
sysup-pkgs strata         # 仅更新 Strata
sysup-pkgs vi-tabs        # Firefox 扩展，按 Mozilla 的文件 ID 跟踪
sysup-pkgs glsl-analyzer-vsix  # RSCode 的 GLSL 离线安装包，已安装的扩展由编辑器更新
```

第一次激活前或不使用 Nushell 时，直接执行 `nix run .#update-pkgs`，单包用 `nix run .#update-pkgs -- zener`。`nix flake update` 本身只更新 Flake 输入。更新命令不切换系统、不提交。检查 `git diff`，再运行 `sysrebuild wenjiu`。

- 新增或移除 Flake 输入时，同步调整 `home/modules/develop/cli/sysup.nu`。`nix flake check` 会检查每个直接输入恰好属于一个更新分组。
- 系统和 Home Manager 共享 `pkgs`，包括 DeckCraft、GridCraft、PDFCraft 和 WordCraft，随 `sysup-core` 更新。微信、Discord 和腾讯会议使用 `pkgsLazy`。缓存和信任密钥集中在 `nixos/core/nix.nix`。Noctalia 保留上游锁定的依赖以使用二进制缓存。
- `pkgs/nvfetcher.toml` 定义上游和下载规则，`pkgs/*.nix` 负责打包。新增软件时也要在 `pkgs/default.nix` 注册。Home Manager 通过 `pkgs.localApps` 使用这些包。
- `pkgs/_sources/` 只存放 nvfetcher 生成的文件，和 `flake.lock` 一样纳入版本控制，不要手改。Zener 编译器和标准库一起更新。`niri-zoom` 和 `qq-wayland-clipboard` 使用上游的 `Cargo.lock`，新路径会自动标记 `git add -N`，提交时记得包含旧路径的删除。
- 单包验证示例：`nix build --no-link .#zener`。在 `sysup-all` 第二步失败时，`flake.lock` 可能已更新；检查差异后可单独重试 `sysup-pkgs`。

## 邮箱与新邮件通知

Noctalia 栏上的[信封](home/desktop/noctalia/plugins/mail)显示所有收件箱的未读总数。超过 99 封时显示 `99+`，查询不完整时显示 `?`。悬停可查看各账户的计数。左键打开收件箱，右键从默认账户写信，中键同步收件箱。

- 面板可切换账户、筛选未读，按时间显示最近 20 封。点击发件人或主题预览正文，预览保留未读状态。HTML 邮件只提取文字，正文预览最多 32,000 个字符。
- 可切换已读和星标、归档或确认移入废纸篓。移动需要服务器支持相应的文件夹或在 Himalaya 设置 `mailbox.alias.archive`、`mailbox.alias.trash`。移动失败会保留原邮件。
- 写信、回复与附件下载在 Ghostty 中完成。正文用 Alt+Enter 换行，Enter 预览，核对后输入 `send` 才发送。附件保存在下载目录下新建的独立子目录中。
- 插件启动时先显示每个账户最近 20 封邮件的邮件头，再按需在后台补取较早的未读邮件，最多保留 20 封未读邮件的邮件头。补取超过 12 秒时，“未读”页会提示同步不完整，仍可浏览已有邮件。重开面板、切换账户和筛选未读直接使用会话内存中的列表。正文按需读取，关闭预览后不缓存。
- Carillon 收到 IMAP 变化时唤醒插件。新邮件按新增数量补取并核对 UID，已读和星标变化直接更新列表。邮件移出收件箱或 UID 不匹配时重新同步相关账户。
- 插件没有定时轮询。距上次完整同步满 5 分钟后再打开面板，会先显示已有列表，再在后台同步。系统从休眠恢复时也会同步。可用 `noctalia msg panel-toggle wenjiu/mail:inbox` 开关面板，用 `noctalia msg plugin wenjiu/mail:counts all refresh` 手动同步。

切换系统后打开新的 Nushell。先在邮箱服务商处开启 IMAP 和 SMTP，准备客户端授权码或应用专用密码。运行 `mail-add` 时给每个邮箱取一个不同的名字，按提示在本机输入邮箱地址和授权码。第一个账户是默认账户。

```nushell
mail-add personal
himalaya account check -a personal
mail-inbox                 # 所有账户最近的 20 封邮件
mail-inbox 50 | where unread
himalaya message read -a personal 123  # 用列表中的账户名和邮件 ID
```

`mail-add` 可识别 QQ、Foxmail、163、126 和 Gmail 的服务器。其他邮箱可用 `mail-add school --imap imap.example.org --smtp smtp.example.org`，默认走 TLS 993 和 465。SMTP 使用 587 时加 `--starttls`。仅支持 OAuth 的账号需要在 [Himalaya 配置](https://github.com/pimalaya/himalaya/blob/v2.2.1/config.sample.toml)里单独设置 IMAP 和 SMTP 的令牌命令。

账户配置保存在本机 `~/.config/himalaya/config.toml`，授权码由 GNOME 密钥环保存。更换授权码可运行 `secret-tool store --label=Himalaya service himalaya account personal`。删除账户时移除对应的 TOML 段，并用 `secret-tool clear service himalaya account personal` 删除该账户的密钥。手动修改后运行 `systemctl --user restart carillon`。

[Carillon](home/modules/media/mail/default.nix) 随图形会话启动，从 Himalaya 的 IMAP 账户生成临时配置，监听每个收件箱。新邮件通知显示账户、发件人和主题。无 IMAP 账户时跳过启动。用 `systemctl --user status carillon` 查看监听服务，用 `himalaya account check -a personal` 检查该账户的登录和连接。

## 输入法

在 [input-method.nix](home/modules/essential/input-method.nix) 的 `fcitx5.settings` 中修改输入法组、快捷键、候选框和 WowType 偏好。首次登录即可用 `Ctrl+Space` 在美式键盘和 WowType 之间切换，各应用共享中英文状态。候选框沿用桌面主字体，明暗主题跟随系统。 编辑区预输入的拼音用空格分音节，避免网页代码块把单引号当成字符串标记。微信启动器单独清除 `QT_IM_MODULE`，让微信在 Wayland 下选择原生输入协议。

Home Manager 按文件管理 `~/.config/fcitx5/` 下的 `config`、`profile` 和 `conf/{classicui,wowtype,chttrans}.conf`。图形设置工具对这些文件的修改可能在下次激活时被覆盖。个人词库、学习记录和缓存留在本机。

## 字体

在 `nixos/desktop/fonts.nix` 统一设置主字体和回退顺序。界面、正文和等宽文本默认都用 [NianMono](https://github.com/Euphrosina/NianMono)。Noto 补充中日韩字符、其他文字、符号、公式、乐谱和彩色表情，Symbols Nerd Font Mono 补终端图标，Jigmo 补生僻汉字。Home Manager 从系统配置读取主字体，Noctalia 继续管理主题和 CSS。网页自带字体、文档内嵌字体和沙箱应用可能有自己的选择。

切换系统并重新登录后，可用以下命令检查实际匹配结果。

```nushell
fc-match sans-serif
fc-match -s monospace
ghostty +show-face --string="Aa中文𠮷𠀀한󰏖🚀𝑥𝄞"
```

## Winc 与 Agent

用 `winc .` 打开项目，在「设置 → 插件」中启用「智能体」并按需授权。Home Manager 不预选智能体、模型或角色，不改对话内容。已有对话切换智能体会打开新标签，不会自动转移上下文。

- 在智能体列表选择内置「Codex」。Winc Agent 1.1.5 能识别本机的 `codex-acp`，和旧的自定义命令共用 Nix 提供的 Codex 和通知脚本。避免点击「下载并安装」，插件会优先使用自己缓存的适配器。
- 要继续旧对话，在原项目打开智能体面板，等待已保存的标签恢复。也可以从「历史记录」选择原对话。切换智能体和「新对话」都会另开会话。删除自定义入口会同时清除该入口在插件中的历史和标签，迁移后先确认原对话能恢复。
- Google Antigravity 和 OpenCode：可在智能体列表中选择，或用「自定义」运行本机的 `agy acp` 或 `opencode acp`（命令与参数分开填）。

按 `Ctrl+Shift+P` 搜「智能体：打开插件设置」。勾选「此项目使用单独的设置」后即可仅对这个项目开启「简洁模式」，隐藏已完成的工具调用和思考行。要恢复完整显示，只需取消「简洁模式」。

受管插件使用本机 `codex-acp` 时，每个对话独立判断任务是否完成。同一对话连续排队的多条消息只在最后一条正常结束且队列已空时提示一次。单条消息正常结束时照常提示。取消或报错时不发完成通知，等待授权时仍立即播放短提示音。其他本机 ACP 智能体也可以用插件专用命令 `acp-notify`，例如 OpenCode 的参数分两行填 `opencode` 和 `acp`。

完成时，PipeWire 播放一次 `end-turn.wav`，保留 4 dB 增益和 300 毫秒蓝牙唤醒静音。Noctalia 在右上角显示项目名 10 秒，关闭这类通知的系统音，避免重复响铃。左击通知卡片返回对应的 Winc 窗口，右击或超时关闭。应用配置后重启 Winc，原有命令和参数无需更改。

[通知脚本](home/modules/develop/editor/winc-notify.nu) 用 Winc 进程和项目名识别 Niri 窗口，点击时核对窗口 ID。同名目录或自定义项目名无法唯一匹配时，交给 Winc 按完整目录定位。跳转的目标是项目窗口，同一窗口内的多个对话标签仍由 Winc 管理。

`sysup-pkgs winc` 一起更新编辑器和官方 Agent 插件源码。Nix 在编译插件时应用[队列通知补丁](pkgs/winc-agent/notifications.patch)，更新时需核对补丁和 [Cargo.lock](pkgs/winc-agent/Cargo.lock)。Winc 不扫描软链接插件，Home Manager 激活时会同步 `~/.config/winc/plugins/winc.agent/` 中带 `.nix-managed` 标记的安装，不会接管手动安装的同名目录。请用上述命令更新受管插件。

已启用的受管插件更新时，如果原授权对应当前安装的版本，且新旧插件的权限声明、启动入口和页面定义相同，Home Manager 只更新 `~/.local/state/winc/state.json` 中该授权的版本号。已撤销和待确认的权限保持原样，手动禁用的插件保持关闭。首次安装或权限、入口变化时，仍需在 Winc 中确认。

更新 Winc 主程序或补丁后，保存工作并关闭所有 Winc 窗口，再从外部终端运行 `winc .`。内置「重启」会沿用旧的 Nix Store 路径，可能提示新命令不存在。要保留旧窗口并单独验证新版，可用 `winc --new-instance .`。

Winc 0.4.0 的主程序由 Nix 从源码构建。升级到其他版本会恢复使用官方二进制，并清理仍为旧默认值的四个聚焦快捷键。用户自定义绑定保留，届时需复查以下补丁。

- `pkgs/winc-focus.patch` 增加四个聚焦命令。按 `Alt+Shift+H` 聚焦文件树，`Alt+Shift+J` 聚焦终端，`Alt+Shift+K` 回到当前编辑区，`Alt+Shift+L` 聚焦 Agent 输入框。面板关闭时自动展开，重复按键不会收起面板。
- `pkgs/winc-ime.patch` 修复中文输入法组字跨行后对话框仍只有一行的问题。在 Agent 输入框里打字到行尾，再输入拼音并选词，检查输入框能否随文字展开、清空后缩回一行。
- `pkgs/winc-paste-images.patch` 让 Agent 输入框的 `Ctrl+V` 自动处理大图。剪贴板位图优先使用 PNG，普通 4K 截图只要编码后不超过 3 MB 就能保留原分辨率。超出限制时，不透明图片可转为 JPEG，透明图片保留 PNG，必要时等比缩小。只转换附件副本，剪贴板和文件原件保持不变。

粘贴时，原图最多 4000 万像素。从文件管理器复制 PNG 或 JPEG 时，每个文件还需在 32 MiB 以内。处理后的每张附件最多 1600 万像素、300 万字节。拖放和回形针选图仍使用插件原有的限制。

`home/modules/develop/editor/winc-settings.nix` 在 Winc 的 VS Code 键位方案上自定义快捷键。激活时合并到可写的 `~/.config/winc/config.json`，声明的键优先，其他设置保留。首次改写已有配置前备份为 `config.json.before-nix`。Noctalia 将深色主题写入 `~/.config/winc/themes/noctalia-dark.json`。

- `Alt+方向键` 循环切换分屏，左/上为上一屏，右/下为下一屏。编辑区与终端各自循环。`Ctrl+K` 后按 `→` 或 `↓` 创建分屏，改按 `Alt+↑/↓` 移动代码行。
- `Ctrl+V`：在终端粘贴。`Ctrl+Shift+L`：清空终端。
- 用 `Ctrl+?` 或 `Ctrl+Alt+B` 展开或收起 Agent 面板，用 `Ctrl+>` 或 `Ctrl+Alt+I` 添加选区。须先在插件设置中启用并授权 Agent。

### Codex 委派给 DeepSeek

Home Manager 将 `deepseek-go` 安装到 `~/.codex/skills/`。Winc 继续使用 `codex-acp`。新会话可自动选用，也可输入「$deepseek-go 请并行检查这次改动的正确性和文档一致性」。主会话负责筛选文件、核对结果、应用补丁和测试。

子任务通过本机 `opencode run` 使用已登录的 OpenCode Go。探索用 V4.1 Flash，文档提取用 Flash Fast，审查和补丁草拟用 V4 Pro。每个任务只复制指定文件到临时目录，禁用 Shell 和编辑工具。任务内容及读取的文件会发给外部模型，OpenCode 会在本机保留归档会话。

首次使用前在 Go 工作区关闭 **Use balance**，避免超额自动扣余额。脚本限定 Go 渠道，无法控制服务端扣费设置。可用 `opencode auth list` 和 `opencode models` 确认登录状态和可见模型。

## FlatPak List
- flathub cn.lceda.LCEDAPro

- pull and generate
```nushell
git pull git@github.com:CodeWenjiu/nixos-config.git
mkdir hosts/<your_host>
sudo nixos-generate-config --show-hardware-config | hosts/<your_host>/hardware-configuration.nix
```

- add your own host in flake.nix like `wenjiu`
    - better mount your data `/mnt/data`

- match
```nushell
sudo nixos-rebuild switch --flake .#<your_host>
```

- boot loader
nixos can not modify boot order
if you want to use grub which is configuated by this repository
try
```nushell
nix-shell -p efibootmgr --run "efibootmgr -v" # get the NixOS-boot num which direct to grub
nix-shell -p efibootmgr --run "sudo efibootmgr -o <NixOS-boot num>,<other_boot_sequence>"
```

- vscode server
```nushell
systemctl --user enable auto-fix-vscode-server.service
systemctl --user start auto-fix-vscode-server.service
```

## 更新系统和本地软件包

在仓库根目录运行：

```nushell
sysup-pkgs strata  # 单独更新；也支持 cloudy、winc、horizon-launcher、zener、niri-zoom
sysup-pkgs         # 只更新 pkgs/ 下的本地软件包
sysup-all          # 先 nix flake update，再 sysup-pkgs
```

第一次激活前或不使用 Nushell 时，直接执行 `nix run .#update-pkgs`，单包用 `nix run .#update-pkgs -- zener`。`nix flake update` 本身只更新 Flake 输入。更新命令不切换系统、不提交。检查 `git diff`，再运行 `sysrebuild wenjiu`。

- `pkgs/nvfetcher.toml` 定义上游和下载规则，`pkgs/*.nix` 负责打包。新增软件时也要在 `pkgs/default.nix` 注册。Home Manager 通过 `pkgs.localApps` 使用这些包。
- `pkgs/_sources/` 只存放 nvfetcher 生成的文件，和 `flake.lock` 一样纳入版本控制，不要手改。Zener 编译器和标准库一起更新；`niri-zoom` 使用上游的 `Cargo.lock`，新路径会自动标记 `git add -N`，提交时记得包含旧路径的删除。
- 单包验证示例：`nix build --no-link .#zener`。在 `sysup-all` 第二步失败时，`flake.lock` 可能已更新；检查差异后可单独重试 `sysup-pkgs`。

## Winc 与 Agent

Winc 和 Zed 并存，不改变默认编辑器。用 `winc .` 打开项目，在「设置 → 插件」中启用「智能体」并按需授权。Home Manager 不预选智能体、模型或角色，不写入会话状态。已有对话切换智能体会打开新标签，不会自动转移上下文。

- Codex：在智能体列表选择「自定义…」，命令填 `codex-acp`，参数留空，点击「保存并连接」。Nix 提供的适配器复用本机的 `codex`。内置 Codex 条目只检查 Winc 的 npm 缓存，即使已通过 Nix 安装也可能显示「未安装」，无需点击安装。
- Google Antigravity 和 OpenCode：可在智能体列表中选择，或用「自定义」运行本机的 `agy acp` 或 `opencode acp`（命令与参数分开填）。

受管插件在本机用自定义命令 `codex-acp` 时，等待授权会播放短促的 `message.oga`，一轮正常结束会播放 `complete.oga`，取消时静音。首次应用配置后重启 Winc，原有命令和参数无需更改。其他本机 ACP 智能体也可以用插件专用命令 `acp-notify`，例如 OpenCode 的参数分两行填 `opencode` 和 `acp`。提示音来自 FreeDesktop 音效主题，由 PipeWire 播放，不影响 Zed 和终端。

`sysup-pkgs winc` 一起更新编辑器、官方 Agent 插件及其 Linux 二进制。Winc 不扫描软链接插件，Home Manager 激活时会同步 `~/.config/winc/plugins/winc.agent/` 中带 `.nix-managed` 标记的安装；不会接管手动安装的同名目录。请用上述命令更新受管插件，而不是在编辑器中重装。

`home/modules/develop/editor/winc-settings.nix` 在 Winc 的 VS Code 键位方案上适配 Zed。激活时合并到可写的 `~/.config/winc/config.json`，声明的键优先，其他设置保留。首次改写已有配置前备份为 `config.json.before-nix`。`winc-theme.path` 监听 Noctalia 生成的 Zed 主题，转换为 Winc 的 `noctalia-dark.json`。

- `Alt+方向键` 或 `Alt+Shift+H/J/K/L`：Winc 0.4 只支持循环切换分屏，左/上为上一屏，右/下为下一屏。编辑区与终端各自循环。`Ctrl+K` 后按 `→` 或 `↓` 创建分屏，改按 `Alt+↑/↓` 移动代码行。
- `Ctrl+V`：在终端粘贴。`Ctrl+Shift+L`：清空终端。
- `Ctrl+?` 或 `Ctrl+Alt+B`：打开 Agent；`Ctrl+>` 或 `Ctrl+Alt+I`：添加选区。须先在插件设置中启用并授权 Agent。

### Codex 委派给 DeepSeek

Home Manager 将 `deepseek-go` 安装到 `~/.codex/skills/`。Winc 继续使用 `codex-acp`。新会话可自动选用，也可输入「$deepseek-go 请并行检查这次改动的正确性和文档一致性」。主会话负责筛选文件、核对结果、应用补丁和测试。

子任务通过本机 `opencode run` 使用已登录的 OpenCode Go。探索用 V4.1 Flash，文档提取用 Flash Fast，审查和补丁草拟用 V4 Pro。每个任务只复制指定文件到临时目录，禁用 Shell 和编辑工具。任务内容及读取的文件会发给外部模型，OpenCode 会在本机保留归档会话。

首次使用前在 Go 工作区关闭 **Use balance**，避免超额自动扣余额。脚本限定 Go 渠道，无法控制服务端扣费设置。可用 `opencode auth list` 和 `opencode models` 确认登录状态和可见模型。

## FlatPak List
- flathub cn.lceda.LCEDAPro

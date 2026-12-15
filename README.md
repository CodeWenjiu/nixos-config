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
sysup-pkgs strata  # 单独更新；也支持 netodia、horizon-launcher、zener、niri-zoom
sysup-pkgs         # 只更新 pkgs/ 下的本地软件包
sysup-all          # 先 nix flake update，再 sysup-pkgs
```

第一次激活前或不使用 Nushell 时，直接执行 `nix run .#update-pkgs`，单包用 `nix run .#update-pkgs -- zener`。`nix flake update` 本身只更新 Flake 输入。更新命令不切换系统、不提交。检查 `git diff`，再运行 `sysrebuild wenjiu`。

- `pkgs/nvfetcher.toml` 定义上游和下载规则，`pkgs/*.nix` 负责打包。新增软件时也要在 `pkgs/default.nix` 注册。Home Manager 通过 `pkgs.localApps` 使用这些包。
- `pkgs/_sources/` 只存放 nvfetcher 生成的文件，和 `flake.lock` 一样纳入版本控制，不要手改。Zener 编译器和标准库一起更新；`niri-zoom` 使用上游的 `Cargo.lock`，新路径会自动标记 `git add -N`，提交时记得包含旧路径的删除。
- 单包验证示例：`nix build --no-link .#zener`。在 `sysup-all` 第二步失败时，`flake.lock` 可能已更新；检查差异后可单独重试 `sysup-pkgs`。

## FlatPak List
- flathub cn.lceda.LCEDAPro

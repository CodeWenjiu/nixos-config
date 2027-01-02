{
  description = "wenjiu's NixOS configuration";

  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs?ref=nixos-unstable";

    # Second, independently-locked nixpkgs pool for slow-moving, non-critical
    # packages. Main nixpkgs rolls fast; this pool is updated lazily via
    # `nix flake update nixpkgs-lazy` (see sysup-extra in sysup.nu).
    nixpkgs-lazy.url = "github:nixos/nixpkgs?ref=nixos-unstable";

    # WowType：fcitx5 的拼音输入法（Rust 引擎 + C++ addon）。官方 flake 同时
    # 提供 packages.default 和 overlay。跟 release 分支，不用 main。
    wowtype = {
      url = "github:Gloridust/WowType/release";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # 上游 flake 直接打包 Linux 预编译版。
    rscode = {
      url = "github:rokartur/rscode";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # 自己写的 Rigili（GPUI 的 bilibili 客户端）。用 github: 而不是 path:
    # path 类型的 input 会无视 .gitignore 把整个目录拷进 store，而这个仓库的
    # target/ 有 60 GB 级别。
    # 注意：github input 钉住的是已推送的 commit，所以改完代码要 commit + push
    # 再 `nix flake update rigili`。日常开发别走这条，用 `nix develop` 或把
    # target/release/rigili 软链到 ~/.apps（已在 sessionPath 里）。
    rigili = {
      url = "github:CodeWenjiu/rigili";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    endfield-remote = {
      url = "github:CodeWenjiu/endfield_remote";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # boot
    minegrub-theme.url = "github:Lxtharia/minegrub-theme";

    vscode-server.url = "github:nix-community/nixos-vscode-server";
    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # Actively maintained fork of sodiboo/niri-flake: its niri-unstable
    # follows the niri main branch and has a binary cache. The original's
    # overlay has been broken since 25.05 (sodiboo/niri-flake#1365).
    niri = {
      url = "github:epireyn/niri-flake";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # Noctalia 的官方 Cachix 缓存按它自己锁定的 nixpkgs 构建：follows
    # nixpkgs 会改变 derivation hash，导致 cache miss。cachix 分支始终
    # 指向最新一个已被缓存的 commit，避免跟到还没缓存的 main。
    noctalia = {
      url = "github:noctalia-dev/noctalia/cachix";
    };
  };

  outputs = inputs@{ nixpkgs, ... }:
    let
      wenjiu = nixpkgs.lib.nixosSystem {
        specialArgs = { inherit inputs; };
        modules = [ ./hosts/wenjiu ];
      };
      inherit (wenjiu) pkgs config;
      inherit (pkgs.stdenv.hostPlatform) system;
    in
    {
      nixosConfigurations = { inherit wenjiu; };
      packages.${system} = pkgs.localApps;

      checks.${system} = {
        wenjiu = config.system.build.toplevel;
        sysup = import ./checks/sysup.nix {
          inherit pkgs;
          inputNames = builtins.attrNames (removeAttrs inputs [ "self" ]);
        };
        firefox-keys = import ./checks/firefox-keys.nix { inherit pkgs; };
        mail = import ./checks/mail.nix { inherit pkgs; };
        mail-action = import ./checks/mail-action.nix { inherit pkgs; };
        mail-panel = import ./checks/mail-panel.nix {
          inherit pkgs;
          noctalia = inputs.noctalia.packages.${system}.default;
        };
        noctalia-settings = import ./checks/noctalia.nix { inherit pkgs; };
        rscode = import ./checks/rscode.nix {
          inherit pkgs;
          rscode = inputs.rscode.packages.${system}.default;
        };
        winc-agent = import ./checks/winc-agent.nix { inherit pkgs; };
        winc-notifications = import ./checks/winc-notifications.nix { inherit pkgs; };
        mihomo = import ./checks/mihomo.nix {
          inherit pkgs;
          injectRules = config.systemd.services.mihomo.serviceConfig.ExecStartPre;
        };
        mihomo-panel = import ./checks/mihomo-panel.nix {
          inherit pkgs;
          noctalia = inputs.noctalia.packages.${system}.default;
        };
      };
    };
}

{
  description = "wenjiu's NixOS configuration";

  nixConfig = {
    extra-substituters = [
      "https://nix-community.cachix.org"
      "https://niri-epireyn.cachix.org"
    ];
    extra-trusted-public-keys = [
      "nix-community.cachix.org-1:mB9FSh9qf2dCimDSUo8Zy7bkq5CX+/rkCWyvRCYg3Fs="
      "niri-epireyn.cachix.org-1:tlVyFN7CtsDT+ZcLPS+ekFWeT1X6X4OqvWqbBMyIzFA="
    ];
  };

  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs?ref=nixos-unstable";

    # Second, independently-locked nixpkgs pool for slow-moving, non-critical
    # packages. Main nixpkgs rolls fast; this pool is updated lazily via
    # `nix flake update nixpkgs-lazy` (see sysup-extra in shell.nix).
    nixpkgs-lazy.url = "github:nixos/nixpkgs?ref=nixos-unstable";

    # Craft 系列（DeckCraft 等）的社区打包，直接跟上游 release。
    nix-craftapps = {
      url = "github:olafkfreund/nix-craftapps";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # WowType：fcitx5 的拼音输入法（Rust 引擎 + C++ addon）。官方 flake 同时
    # 提供 packages.default 和 overlay。跟 release 分支，不用 main。
    wowtype = {
      url = "github:Gloridust/WowType/release";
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

    # boot
    minegrub-theme.url = "github:Lxtharia/minegrub-theme";

    # nur.url = "github:nix-community/NUR";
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

    noctalia = {
      url = "github:noctalia-dev/noctalia-shell";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    {
      self,

      minegrub-theme,

      nixpkgs,
      nixpkgs-lazy,
      # nur,
      vscode-server,
      home-manager,

      niri,
      ...
    }@inputs:
    let
      lib = nixpkgs.lib;

      # Cross-built xaga artifacts for the x86_64 build machine. The xaga NixOS
      # closure still builds natively for aarch64; these let us iterate on
      # kernel/initramfs/boot.img without binfmt or a remote builder.
      pkgsX86 = nixpkgs.legacyPackages.x86_64-linux;
      pkgsCrossXaga = pkgsX86.pkgsCross.aarch64-multiplatform;
      xagaKernel = pkgsCrossXaga.callPackage ./platform/aarch64/mediatek/linux-mt6895.nix { };
      xagaInitramfs = pkgsCrossXaga.callPackage ./platform/aarch64/mediatek/xaga-initramfs.nix { };

      # 每台主机的骨架。system 由 host 自己声明，加机器不用改这里。
      #
      #   system        目标平台（x86_64-linux / aarch64-linux）
      #   hostPath      hosts/<name>，里面放 hardware-configuration.nix 和主机差异
      #   user          桌面栈的 Home Manager 用户
      #   desktop       是否装桌面栈（niri/noctalia/craftapps/vscode-server/HM）
      #   extraModules  该主机额外的模块
      mkHost =
        {
          system,
          hostPath,
          user ? "wenjiu",
          desktop ? true,
          extraModules ? [ ],
        }:
        lib.nixosSystem {
          inherit system;
          specialArgs = { inherit inputs nixpkgs-lazy; };
          modules =
            [
              hostPath

              {
                nixpkgs.config.allowUnfree = true;
                # Provides pkgs.niri-unstable from the niri flake input.
                nixpkgs.overlays = [ inputs.niri.overlays.niri ];
              }

              # nixpkgs and home-manager both define programs.noctalia — keep flake's
              { disabledModules = [ "programs/wayland/noctalia.nix" ]; }
            ]
            ++ lib.optionals desktop [
              minegrub-theme.nixosModules.default

              inputs.noctalia.nixosModules.default

              # Craft 系列：系统层只负责 /usr/share/fonts 链接；
              # 具体启用哪些 app 在 Home Manager 的 doc.nix 里选。
              inputs.nix-craftapps.nixosModules.default
              { programs.craftapps.enable = true; }

              vscode-server.nixosModules.default
              (
                { ... }:
                {
                  services.vscode-server.enable = true;
                }
              )

              inputs.home-manager.nixosModules.home-manager
              {
                home-manager.useGlobalPkgs = false;
                home-manager.useUserPackages = true;
                home-manager.backupFileExtension = "backup";
                # Apps (zed, etc.) rewrite their HM-managed files in place;
                # clobber stale .backup files instead of aborting activation.
                home-manager.overwriteBackup = true;

                home-manager.extraSpecialArgs = {
                  inherit inputs;
                };

                home-manager.sharedModules = [
                  inputs.nix-craftapps.homeManagerModules.default
                ];

                home-manager.users.${user} =
                  { ... }:
                  {
                    nixpkgs.config.allowUnfree = true;
                    # home-manager.useGlobalPkgs = false, so the overlay needs to
                    # be applied to the home-manager pkgs as well.
                    nixpkgs.overlays = [ inputs.niri.overlays.niri ];
                    imports = [
                      (import ./home/home.nix)
                    ];
                  };
              }

              # Ensure home-manager service restarts on rebuild
              (
                { config, ... }:
                {
                  systemd.services."home-manager-${user}".restartTriggers = [
                    config.home-manager.users.${user}.home.activationPackage
                  ];
                }
              )
            ]
            ++ extraModules;
        };
    in
    {
      packages.x86_64-linux = {
        xaga-kernel = xagaKernel;
        xaga-initramfs = xagaInitramfs;
        xaga-bootimg = pkgsX86.callPackage ./platform/aarch64/mediatek/xaga-bootimg.nix {
          kernel = xagaKernel;
          initramfs = xagaInitramfs;
        };
      };

      # checks 必须按 system 分层，nix flake check 才不会把它当成实例外的输出。
      checks.x86_64-linux.wenjiu =
        self.nixosConfigurations.wenjiu.config.system.build.toplevel;

      nixosConfigurations = {
        wenjiu = mkHost {
          system = "x86_64-linux";
          hostPath = ./hosts/wenjiu_laptop;
        };

        # 小米 Redmi Note 11T Pro (xaga / MT6895)：aarch64 主线移植目标。
        # 只验证求值；真实启动依赖外部 boot.img/LK，见 hosts/xaga/default.nix。
        xaga = mkHost {
          system = "aarch64-linux";
          hostPath = ./hosts/xaga;
          desktop = false;
        };
      };
    };
}

{ inputs, pkgs, ... }:
{
  imports = [ inputs.minegrub-theme.nixosModules.default ];

  boot.loader = {
    efi = {
      canTouchEfiVariables = true;
      efiSysMountPoint = "/boot";
    };
    grub = {
      enable = true;
      efiSupport = true;
      device = "nodev";
      minegrub-theme = {
        enable = true;
        splash = "Hello Wenjiu!";
        background = "background_options/1.8  - [Classic Minecraft].png";
        boot-options-count = 4;
      };
    };
  };

  boot.kernelPackages = pkgs.linuxPackages_latest;
  boot.kernel.sysctl."vm.swappiness" = 10;
  zramSwap = {
    enable = true;
    memoryPercent = 50;
  };
}

{ inputs, pkgs, ... }:
let
  primaryUser = "wenjiu";
in
{
  imports = [
    ./hardware-configuration.nix
    ./data-mount.nix

    ../../nixos/main.nix
    ../../nixos/core/boot.nix
    ../../nixos/hardware/intel.nix
    ../../nixos/hardware/embedded.nix
    ../../nixos/desktop/main.nix

    ../../nixos/services/lan-scan.nix
    ../../nixos/services/mihomo.nix
    ../../nixos/services/tailscale.nix
    ../../nixos/services/gaming.nix
    inputs.vscode-server.nixosModules.default

    ../../nixos/home-manager.nix
  ];

  _module.args = { inherit primaryUser; };
  networking.hostName = "wenjiu";
  time.timeZone = "Asia/Hong_Kong";
  system.stateVersion = "25.05";

  # GameMode uses pkexec, which checks the login shell against /etc/shells.
  environment.shells = [ pkgs.nushell ];

  users.users.${primaryUser} = {
    isNormalUser = true;
    description = primaryUser;
    extraGroups = [
      "networkmanager"
      "wheel"
      "gamemode"
      "video"
      "audio"
      "dialout"
    ];
    shell = pkgs.nushell;
  };

  home-manager.users.${primaryUser}.imports = [
    ../../home/main.nix
    ../../home/platform/x86/intel.nix
  ];

  virtualisation.docker.enable = true;
  services.vscode-server.enable = true;
  services.openssh.enable = true;

  services.xserver.xkb.layout = "cn";
  hardware.bluetooth.enable = true;
  services.fprintd.enable = true;
  boot.kernelModules = [ "uvcvideo" ];

  services.acpid.enable = true;
  services.upower.enable = true;
  services.logind.settings.Login = {
    HandleLidSwitch = "ignore";
    HandleLidSwitchExternalPower = "ignore";
    HandlePowerKey = "poweroff";
    HandlePowerKeyLongPress = "poweroff";
  };
  systemd.sleep.settings.Sleep.HibernateDelaySec = "1800";
}

{ inputs, pkgs, ... }:
{
  imports = [
    ./console.nix
    ./fonts.nix
    ./keyring.nix
    ./niri.nix
    inputs.nix-craftapps.nixosModules.default
  ];

  # Craft needs the system font directory. Applications are chosen in Home Manager.
  programs.craftapps.enable = true;
  environment.pathsToLink = [ "/share/fcitx5/themes" ];

  hardware.graphics = {
    enable = true;
    enable32Bit = pkgs.stdenv.hostPlatform.isx86_64;
  };

  security.rtkit.enable = true;
  services.pipewire = {
    enable = true;
    alsa.enable = true;
    alsa.support32Bit = pkgs.stdenv.hostPlatform.isx86_64;
    pulse.enable = true;
  };

  services.printing.enable = true;
  services.flatpak.enable = true;
  services.udisks2.enable = true;
  services.gvfs.enable = true;
  services.dbus.enable = true;

  programs.nix-ld = {
    enable = true;
    libraries = with pkgs; [
      libinput libxkbcommon fontconfig freetype
      libgbm libdrm expat libpng
    ];
  };

  services.displayManager.sddm = {
    enable = true;
    package = pkgs.kdePackages.sddm;
    wayland.enable = true;
    autoNumlock = true;
    enableHidpi = true;
    theme = "where_is_my_sddm_theme";
    settings.Theme = {
      CursorTheme = "Bibata-Modern";
      CursorSize = 24;
    };
    extraPackages = [ pkgs.where-is-my-sddm-theme ];
  };

  environment.systemPackages = with pkgs; [
    kdePackages.qtmultimedia
    where-is-my-sddm-theme
    acpi
    # Strata's prebuilt preview helpers look in the system profile.
    bubblewrap
  ];
}

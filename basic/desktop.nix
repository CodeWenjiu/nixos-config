{
  pkgs,
  lib,
  ...
}:
{
  # Enable the X11 windowing system.
  # You can disable this if you're only using the Wayland session.
  # services.xserver.enable = true;
  programs.xwayland.enable = true;

  # Let clients drawing their own candidate panels find Fcitx5 themes in the user profile.
  environment.pathsToLink = [ "/share/fcitx5/themes" ];

  # Enable the waylane Desktop Environment.
  services.displayManager.gdm.enable = false;
  services.desktopManager.gnome.enable = false;

  programs.niri = {
    enable = true;
    # Strata handles both FileManager1 and portal file dialogs.
    useNautilus = false;
    # Track niri's git main via the epireyn flake (see flake.nix).
    # This package also provides the session entry + niri.service for login.
    package = pkgs.niri-unstable;
  };
  # noctalia-shell systemd service is deprecated — now spawned from niri's spawn-at-startup
  programs.gpu-screen-recorder.enable = true;

  # https://github.com/Keyitdev/sddm-astronaut-theme/issues/51
  services.displayManager = {
    sddm = {
      enable = true;
      package = pkgs.kdePackages.sddm;
      wayland = {
        enable = true;
      };
      autoNumlock = true;
      enableHidpi = true;
      theme = "where_is_my_sddm_theme";
      settings = {
        Theme = {
          Current = "where_is_my_sddm_theme";
          CursorTheme = "Bibata-Modern";
          CursorSize = 24;
        };
      };
      extraPackages = [
        pkgs.where-is-my-sddm-theme
      ];
    };
  };
  # ACPI
  environment.systemPackages = with pkgs; [
    kdePackages.qtmultimedia
    where-is-my-sddm-theme

    acpi
    # Strata's prebuilt preview helpers look for bwrap in the system profile, not PATH.
    bubblewrap
    xdg-desktop-portal-gtk
  ];

  # XDG Portal configuration
  xdg.portal = {
    enable = true;
    wlr.enable = true;
    extraPortals = with pkgs; [
      xdg-desktop-portal-gtk
      xdg-desktop-portal-wlr
    ];
    config = {
      common = {
        default = [
          "wls"
          "gtk"
        ];
      };
      niri = {
        default = lib.mkForce [
          "wlr"
          "gtk"
        ];
        "org.freedesktop.impl.portal.FileChooser" = lib.mkForce [
          "strata"
          "gtk"
        ];
        # niri's primary screencast path is xdg-desktop-portal-gnome: niri
        # implements org.gnome.Mutter.ScreenCast there, and its SHM fallback
        # (fix for apps like wemeet/feishu) only exists on that path. The wlr
        # portal bypasses niri entirely and is now only used for screenshots.
        "org.freedesktop.impl.portal.ScreenCast" = lib.mkForce "gnome";
        "org.freedesktop.impl.portal.Screenshot" = lib.mkForce "wlr";
      };
    };
  };

  services.acpid = {
    enable = true;
  };

  # Enable UPower for battery management
  services.upower = {
    enable = true;
  };

  services.logind.settings.Login = {
    HandlePowerKey = "poweroff";
    HandlePowerKeyLongPress = "poweroff";
  };

  systemd.sleep.settings.Sleep = {
    HibernateDelaySec = "1800";
  };

  environment.variables = {
    NIXOS_OZONE_WL = "1"; # cause vsc warn for https://github.com/NixOS/nixpkgs/issues/271461
    ELECTRON_OZONE_PLATFORM_HINT = "wayland";
    ELECTRON_ENABLE_WAYLAND = "1";
  };

  # Enable CUPS to print documents.
  services.printing.enable = true;

  # Enable sound with pipewire.
  services.pulseaudio.enable = false;
  security.rtkit.enable = true;
  services.pipewire = {
    enable = true;
    alsa.enable = true;
    pulse.enable = true;
    # JACK 客户端需要时用 `pw-jack <app>`（pkgs.pipewire.jack）包一层，
    # 不开 services.pipewire.jack.enable：它只是把 libjack 软链进全局 profile，
    # 靠 LD_LIBRARY_PATH 影响所有进程，已被 nixpkgs 标记为废弃。
  };

  # Enable touchpad support (enabled default in most desktopManager).
  # services.xserver.libinput.enable = true;

  services.dbus.enable = true;
}

{ inputs, lib, pkgs, ... }:
{
  nixpkgs.overlays = [ inputs.niri.overlays.niri ];
  programs.niri = {
    enable = true;
    package = pkgs.niri-unstable;
    useNautilus = false;
  };
  programs.xwayland.enable = true;
  programs.gpu-screen-recorder.enable = true;

  # Keep Super active immediately for Niri chords. A short solo tap emits F19
  # on release, since Niri's release-only binds have no duration limit.
  services.keyd = {
    enable = true;
    keyboards.default.settings = {
      global = {
        overload_tap_timeout = 250;
        disable_modifier_guard = 1; # Avoid injecting Ctrl when Super is released.
      };
      main.meta = "overload(meta, f19)";
    } // lib.genAttrs [ "control" "shift" "alt" "altgr" "meta" ] (_: {
      # If another modifier was pressed first, this cannot be a solo tap.
      meta = "layer(meta)";
    });
  };

  environment.variables = {
    NIXOS_OZONE_WL = "1";
    ELECTRON_OZONE_PLATFORM_HINT = "wayland";
    ELECTRON_ENABLE_WAYLAND = "1";
  };

  xdg.portal = {
    enable = true;
    wlr.enable = true;
    config = {
      common.default = [ "wlr" "gtk" ];
      niri = {
        default = lib.mkForce [ "wlr" "gtk" ];
        "org.freedesktop.impl.portal.FileChooser" = lib.mkForce [ "strata" "gtk" ];
        # Niri's shared-memory fallback for WeMeet/Feishu uses Mutter ScreenCast.
        "org.freedesktop.impl.portal.ScreenCast" = lib.mkForce "gnome";
        "org.freedesktop.impl.portal.Screenshot" = lib.mkForce "wlr";
      };
    };
  };
}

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

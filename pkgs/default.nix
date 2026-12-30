pkgs:
let
  sources = pkgs.callPackage ./_sources/generated.nix { };
  package = name: pkgs.callPackage (./. + "/${name}.nix") { source = sources.${name}; };
in
{
  nianmono = package "nianmono";
  strata = package "strata";
  cloudy = package "cloudy";
  carillon = package "carillon";
  winc = package "winc";
  winc-agent = pkgs.callPackage ./winc-agent.nix {
    source = sources.winc-agent;
    pluginsSource = sources.winc-plugins;
  };
  horizon-launcher = package "horizon-launcher";
  niri-zoom = package "niri-zoom";
  qq-video = package "qq-video";
  qq-wayland-clipboard = package "qq-wayland-clipboard";
  # The applications consume these archives directly.
  vi-tabs = sources.vi-tabs.src;
  glsl-analyzer-vsix = sources.glsl-analyzer-vsix.src;
  zener = pkgs.callPackage ./zener.nix {
    source = sources.zener;
    stdlibSource = sources.zener-stdlib;
  };

  update-pkgs = pkgs.writeShellApplication {
    name = "update-pkgs";
    runtimeInputs = with pkgs; [
      nvfetcher
      jq
      gitMinimal
      coreutils
      gnused
    ];
    runtimeEnv.NIX_PATH = "nixpkgs=${pkgs.path}";
    text = builtins.readFile ./update.sh;
  };
}

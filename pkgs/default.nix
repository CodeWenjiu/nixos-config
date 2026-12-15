pkgs:
let
  sources = pkgs.callPackage ./_sources/generated.nix { };
  package = name: pkgs.callPackage (./. + "/${name}.nix") { source = sources.${name}; };
in
{
  strata = package "strata";
  netodia = package "netodia";
  horizon-launcher = package "horizon-launcher";
  niri-zoom = package "niri-zoom";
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

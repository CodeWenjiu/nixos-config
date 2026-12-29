{ inputs, pkgs, ... }:
{
  imports = [ inputs.home-manager.nixosModules.home-manager ];

  home-manager = {
    useGlobalPkgs = true;
    useUserPackages = true;
    backupFileExtension = "backup";
    overwriteBackup = true;

    extraSpecialArgs = {
      inherit inputs;
      # Explicitly selected by applications whose upstream downloads are fragile.
      pkgsLazy = import inputs.nixpkgs-lazy {
        inherit (pkgs.stdenv.hostPlatform) system;
        config.allowUnfree = true;
      };
    };
  };
}

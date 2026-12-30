{
  pkgs,
  ...
}:
{
  home.packages = with pkgs; [
    virtualboxKvm
  ];

  programs.direnv = {
    enable = true;
    nix-direnv.enable = true;
    silent = true;
  };

  imports = [
    ./vcs/main.nix
    ./models.nix
    ./circuit.nix
    ./meet.nix
    ./paint.nix
    ./cli/main.nix
    ./editor/main.nix
    ./langs/main.nix
    ./debug.nix
  ];
}

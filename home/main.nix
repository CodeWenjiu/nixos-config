{
  home.stateVersion = "25.05";
  xdg.enable = true;

  imports = [
    ./modules/essential/main.nix
    ./modules/develop/main.nix
    ./modules/media/main.nix
    ./modules/game/main.nix
    ./modules/remote.nix
    ./desktop/main.nix
  ];
}

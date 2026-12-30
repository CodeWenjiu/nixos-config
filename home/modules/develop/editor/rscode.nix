{ config, desktopFont, inputs, lib, pkgs, ... }:
let
  rscode = inputs.rscode.packages.${pkgs.stdenv.hostPlatform.system}.default;
  profile = import ./rscode/profile.nix { inherit desktopFont pkgs rscode; };
in
{
  home.packages = [ rscode ];

  xdg.configFile."noctalia/templates/rscode.json".source = profile.template;
  programs.noctalia.settings.theme.templates.user.rscode = {
    input_path = "${config.xdg.configHome}/noctalia/templates/rscode.json";
    output_path = "${config.home.homeDirectory}/.rscode/${profile.themePath}";
  };

  # RSCode edits its own JSON files and keeps an index of installed extensions.
  home.activation.rscode = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    run ${profile.setup}
  '';
}

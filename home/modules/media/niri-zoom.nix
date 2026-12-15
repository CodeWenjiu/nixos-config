{
  pkgs,
  ...
}:
let
  inherit (pkgs.localApps) niri-zoom;
in
{
  home.packages = [ niri-zoom ];

  # The daemon needs the niri session environment and should stay alive for
  # the whole session, so run it as a user service instead of spawning it from
  # within niri. niri-zoomctl (driven by the Ctrl+scroll binds in
  # ../desktop/noctalia/niri-config.kdl) talks to it over a socket.
  systemd.user.services.niri-zoom = {
    Unit = {
      Description = "niri-zoom magnifier daemon";
      PartOf = [ "graphical-session.target" ];
      After = [ "graphical-session.target" ];
    };
    Service = {
      ExecStart = "${niri-zoom}/bin/niri-zoomd";
      Restart = "on-failure";
    };
    Install.WantedBy = [ "graphical-session.target" ];
  };
}

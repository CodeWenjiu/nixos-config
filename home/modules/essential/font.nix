{ osConfig, ... }:
let
  desktopFont = builtins.head osConfig.fonts.fontconfig.aliases.sans-serif.prefer;
in
{
  # Applications with their own font selectors share the system default.
  _module.args = { inherit desktopFont; };

  # Let Noctalia continue to own the theme and CSS.
  gtk = {
    enable = true;
    font = {
      name = desktopFont;
      size = 10;
    };
  };

  dconf.settings."org/gnome/desktop/interface" = {
    document-font-name = "${desktopFont} 10";
    monospace-font-name = "${desktopFont} 10";
  };
}

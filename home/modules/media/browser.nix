{
  config,
  lib,
  osConfig,
  ...
}:
let
  # Firefox needs the full list for rare Han characters and music symbols.
  # Leave site-supplied fonts (including web icons) enabled.
  inherit (osConfig.fonts.fontconfig) aliases;
  fontPrefs = lib.genAttrs (lib.concatMap
    (lang: map (kind: "font.name-list.${kind}.${lang}") [ "sans-serif" "serif" "monospace" ])
    [ "x-western" "x-unicode" "zh-CN" "zh-TW" "zh-HK" "ja" "ko" ]
  ) (_: lib.concatStringsSep ", " aliases.sans-serif.prefer);
in
{
  # firefox is installed via programs.firefox below
  programs.firefox = {
    enable = true;
    configPath = "${config.xdg.configHome}/mozilla/firefox";

    profiles.default = {
      settings = fontPrefs // {
        "font.name-list.serif.x-math" = lib.concatStringsSep ", " aliases.math.prefer;
        "widget.use-xdg-desktop-portal.file-picker" = 1;
        "browser.startup.homepage" = "https://www.google.com";
        "browser.search.defaultenginename" = "Google";
      };
    };
  };

  home.sessionVariables = {
    BROWSER = "firefox";
  };
}

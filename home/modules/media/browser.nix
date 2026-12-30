{
  config,
  lib,
  osConfig,
  pkgs,
  ...
}:
let
  firefox = config.programs.firefox;
  profileDir = "${firefox.profilesPath}/${firefox.profiles.default.path}";
  # Firefox's shortcut editor doesn't expose next/previous tab on Linux.
  viTabsId = "vi-tabs@protonmail.com";
  viTabs = pkgs.fetchurl {
    url = "https://addons.mozilla.org/firefox/downloads/file/4826506/vi_tabs-0.2.1.xpi";
    hash = "sha256-xMwvLPlBd+PgVN/X84VjbFKEJb4e9BCXszWddJatLm4=";
  };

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

    policies.ExtensionSettings.${viTabsId} = {
      installation_mode = "normal_installed";
      install_url = "file://${viTabs}";
      updates_disabled = true;
    };

    profiles.default = {
      settings = fontPrefs // {
        "font.name-list.serif.x-math" = lib.concatStringsSep ", " aliases.math.prefer;
        "widget.use-xdg-desktop-portal.file-picker" = 1;
        "browser.startup.homepage" = "https://www.google.com";
        "browser.search.defaultenginename" = "Google";
      };
    };
  };

  # Firefox caches shortcuts while running. Respect its profile lock.
  home.activation.firefoxKeys = lib.hm.dag.entryAfter [ "linkGeneration" ] ''
    run ${pkgs.util-linux}/bin/flock --fcntl --nonblock -E 75 "${profileDir}/.parentlock" \
      ${lib.getExe pkgs.nushell} --no-config-file ${./firefox-keys.nu} \
      "${profileDir}" "${viTabsId}" || {
        if [[ $? == 75 ]]; then
          echo "Firefox is running. Close it before rebuilding to apply changed shortcuts." >&2
        else
          echo "Could not update Firefox shortcuts in ${profileDir}." >&2
        fi
      }
  '';

  home.sessionVariables = {
    BROWSER = "firefox";
  };
}

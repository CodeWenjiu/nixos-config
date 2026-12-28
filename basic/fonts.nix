{ lib, pkgs, ... }:
let
  family = "NianMono";
  emoji = "Noto Color Emoji";
  fallbacks = [
    "Noto Sans Mono CJK SC"
    emoji
    "Symbols Nerd Font Mono"
    "Noto Sans Symbols 2"
    "Noto Sans Living"
    "Noto Music"
    "Jigmo2"
    "Jigmo3"
  ];

  # The merged fonts cover modern and historical scripts in four families.
  # Keep a real MATH table, symbols and music without exposing all of Noto.
  notoExtras = pkgs.runCommandLocal "noto-extras" { } ''
    install -Dm444 -t "$out/share/fonts/opentype" \
      ${pkgs.noto-fonts}/share/fonts/noto/Noto{SansMath,SansSymbols2,Music}-Regular.otf
  '';
in
{
  # Craft scans /usr/share/fonts (linked by nix-craftapps). SDDM and kmscon
  # also need these fonts before the user's Home Manager profile is available.
  fonts = {
    enableDefaultPackages = false;
    packages = [
      (import ../pkgs pkgs).nianmono
      pkgs.noto-fonts-cjk-sans
      pkgs.noto-fonts-color-emoji
      pkgs.nerd-fonts.symbols-only
      pkgs.noto-fonts.megamerge
      notoExtras
      pkgs.jigmo # Rare Han extensions, including planes 2 and 3.
    ];

    fontconfig = {
      # Use strong aliases below instead of the default weak substitutions for
      # missing faces such as Arial and SimSun. Keep explicit font requests first.
      defaultFonts = {
        sansSerif = [ ];
        serif = [ ];
        monospace = [ ];
        emoji = [ emoji ];
      };

      aliases = {
        ${family}.accept = fallbacks;
        # Use the dedicated MATH table for formulas, not for Arabic prose.
        math.prefer = [ "Noto Sans Math" ];
      } // lib.genAttrs [
        "sans-serif"
        "serif"
        "monospace"
        "system-ui"
        "ui-sans-serif"
        "ui-serif"
        "ui-monospace"
      ] (_: {
        binding = "strong";
        prefer = [ family ] ++ fallbacks;
      });
    };
  };
}

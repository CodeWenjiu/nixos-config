{ config, ... }:
{
  # The in-kernel VT (Ctrl+Alt+F*) only accepts PSF console fonts, and those
  # top out at 512 glyphs — no CJK, no Nerd Font icons. kmscon is a userspace
  # KMS terminal that can use the system fonts and their fallbacks.
  services.kmscon = {
    enable = true;
    useXkbConfig = true;
    config = {
      font-name = builtins.head config.fonts.fontconfig.aliases.monospace.prefer;
      term = "xterm-256color";
    };
  };
}

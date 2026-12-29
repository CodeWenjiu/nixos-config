{ desktopFont, ... }:
{
  # Keep Zed available during the switch to Winc. Existing keymaps, agent
  # settings, extensions and conversations stay under Zed's control.
  programs.zed-editor = {
    enable = true;
    userSettings = {
      theme = "Noctalia Dark";
      ui_font_family = desktopFont;
      buffer_font_family = desktopFont;
      terminal.font_family = desktopFont;
      terminal.shell.program = "nu";
    };
  };

  programs.nushell.shellAliases.zed = "zeditor";
}

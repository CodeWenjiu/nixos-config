{ desktopFont, lib, pkgs, ... }:
{
  programs.zed-editor = {
    enable = true;

    extraPackages = with pkgs; [
      github-mcp-server
    ];

    # 交给模块自己管：声明值会在 activation 时合并进 ~/.config/zed/settings.json，
    # 得到一个普通文件（Zed 能写），而不是指向 store 的只读软链。
    # 注意合并方向是「声明值覆盖文件」：这里列出的键每次 rebuild 都会被重写，
    # 只有文件里独有的键能保留下来。
    userSettings = lib.recursiveUpdate (builtins.fromJSON (builtins.readFile ./zed-settings.json)) {
      ui_font_family = desktopFont;
      buffer_font_family = desktopFont;
      terminal.font_family = desktopFont;
    };
    userKeymaps = builtins.fromJSON (builtins.readFile ./zed-keymap.json);
  };

  programs.nushell.extraConfig = ''
    $env.config.buffer_editor = "zeditor";
  '';

  home.packages = with pkgs; [
    package-version-server
  ];
}

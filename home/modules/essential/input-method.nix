{
  desktopFont,
  lib,
  pkgs,
  inputs,
  ...
}:
let
  wowtype = inputs.wowtype.packages.${pkgs.stdenv.hostPlatform.system}.default;
  groupName = "默认";

  # 不设 GTK_IM_MODULE，让 GTK 在 Wayland 下使用原生输入协议。
  # waylandFrontend 会为 XWayland 下的 GTK 应用写入 gtk-im-module。
  imVariables = {
    QT_IM_MODULE = "fcitx";
    XMODIFIERS = "@im=fcitx";
    SDL_IM_MODULE = "fcitx";
    INPUT_METHOD = "fcitx";
    GLFW_IM_MODULE = "ibus";
    # WowType 的首次启动助手还会写入候选框主题，这里统一交给 Home Manager。
    WOWTYPE_NO_UPDATE_CHECK = "1";
  };
in
{
  i18n.inputMethod = {
    type = "fcitx5";
    enable = true;
    fcitx5 = {
      waylandFrontend = true;

      settings = {
        globalOptions = {
          Behavior = {
            ShareInputState = "All";
            resetStateWhenFocusIn = "No";
          };
          "Hotkey/TriggerKeys"."0" = "Control+space";
          "Hotkey/AltTriggerKeys"."0" = "Control+space";
        };

        inputMethod = {
          GroupOrder."0" = groupName;
          "Groups/0" = {
            Name = groupName;
            "Default Layout" = "us";
            DefaultIM = "wowtype";
          };
          "Groups/0/Items/0".Name = "keyboard-us";
          "Groups/0/Items/1".Name = "wowtype";
        };

        addons = {
          classicui.globalSection = {
            Font = ''"${desktopFont} 10"'';
            Theme = "wowtype";
            DarkTheme = "wowtype-dark";
            UseDarkTheme = true;
          };
          wowtype.globalSection = {
            WindowMode = "Same";
            ShiftToggle = "Off";
            DateTime = false;
            Calculator = false;
            CheckUpdate = false;
            SettingsAccent = "Blue";
          };
          chttrans.globalSection.Hotkey = "";
        };
      };

      # fcitx5 包自带 XDG autostart（profile 的 etc/xdg/autostart），由 systemd 的
      # xdg-autostart generator 拉起；再开这个服务只会启动第二个实例后立刻退出。
      systemd.enable = false;

      addons = with pkgs; [
        fcitx5-rime
        qt6Packages.fcitx5-chinese-addons
        fcitx5-material-color
        qt6Packages.fcitx5-qt

        wowtype
      ];

      # 只写进 hm-session-vars.sh（登录 shell），GUI 会话用不到；保留给终端应用。
      sessionVariables = imVariables;
    };
  };

  # 逐文件链接，让 Fcitx5 仍能在 conf/ 写入布局缓存和未托管的插件配置。
  xdg.configFile.fcitx5.recursive = true;

  # GTK 4 会优先读取 Home Manager 写入的 fcitx，在这里明确指定 Wayland 优先。
  gtk.gtk4.extraConfig.gtk-im-module = lib.mkForce "wayland:fcitx";

  # 让 wowtype-config、wowtype-check 和 wowtype-show 也能从 PATH 调用。
  home.packages = [ wowtype ];

  # environment.d 由 systemd 用户管理器在登录时读取，niri 与它启动的应用
  # （包括 XWayland 的微信）都会继承。改了之后需要重新登录才生效。
  systemd.user.sessionVariables = imVariables;
}

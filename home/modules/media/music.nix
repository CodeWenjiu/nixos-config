{ pkgs, ... }:

let
  # 上游自己用的 reverse-DNS id。见下面的 xdg.dataFile 注释。
  desktopId = "com.github.helpmeeadice.netodia";

  desktopItem = pkgs.makeDesktopItem {
    name = desktopId;
    desktopName = "Netodia";
    genericName = "Music Player";
    comment = "Cross-platform desktop music player";
    # 走包里那个 wrapper，不要指到 .Netodia-wrapped。
    exec = "netodia %F";
    icon = "netodia";
    categories = [
      "AudioVideo"
      "Audio"
      "Player"
      "Music"
    ];
    keywords = [
      "music"
      "audio"
      "player"
      "library"
      "songs"
      "tracks"
      "mp3"
      "flac"
      "ogg"
    ];
    startupWMClass = "Netodia";
    mimeTypes = [
      "audio/mpeg"
      "audio/flac"
      "audio/x-flac"
      "audio/mp4"
      "audio/x-m4a"
      "audio/ogg"
      "audio/x-vorbis+ogg"
      "audio/x-opus+ogg"
      "audio/wav"
      "audio/x-wav"
      "audio/aac"
      "audio/aiff"
      "audio/x-matroska"
    ];
  };
in
{
  home.packages = with pkgs; [
    pwvucontrol
    localApps.netodia
  ];

  # Netodia 的 desktop_integration 每次启动都会往 ~/.local/share/applications
  # 写一份自己的 .desktop：它靠 rpm -qf / dpkg -S 判断“是否已被包管理器接管”，
  # 而 NixOS 上这两个命令都不存在，所以永远判定为“自己装的”。
  #
  # 那份的 Exec 指向 store 里的 .Netodia-wrapped，绕过了 wrapper 设的
  # LD_LIBRARY_PATH；文件名又是 reverse-DNS，和普通包里的 netodia.desktop
  # 是两个 desktop-id，启动器于是出现两个图标。
  #
  # 用只读的 store 软链占住同一个 id：它写不进去（只留下 debug 日志），入口就只剩
  # 一个，而且 Exec 走 wrapper。应用自己装的同名图标还在，不冲突。
  xdg.dataFile."applications/${desktopId}.desktop".source =
    "${desktopItem}/share/applications/${desktopId}.desktop";
}

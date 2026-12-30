{ pkgs, ... }:
{
  home.packages = with pkgs; [
    deckcraft
    gridcraft
    pdfcraft
    wordcraft
    obsidian
    feishu
    wpsoffice-cn
  ];
}

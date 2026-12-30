{ pkgs, winc }:
let
  inherit (winc) editor terminal tree;
  inherit (pkgs) lib;
  # The extension expects an executable path, not a command with arguments.
  rustAnalyzer = pkgs.writeShellScript "rscode-rust-analyzer" ''
    exec ${winc.lsp.commands.rust} "$@"
  '';
  onOff = enabled: if enabled then "on" else "off";
in
{
  "workbench.colorTheme" = "Noctalia Dark";
  "workbench.startupEditor" = "none";
  "workbench.editor.enablePreview" = tree.previewOnClick;
  "workbench.tree.renderIndentGuides" = if tree.showIndentGuides then "always" else "none";
  "explorer.autoReveal" = tree.autoReveal;
  "window.openFoldersInNewWindow" = onOff editor.openFolderInNewWindow;
  "window.openFilesInNewWindow" = onOff editor.openFilesInNewWindow;
  "diffEditor.renderSideBySide" = false;

  "editor.fontFamily" = editor.font;
  "editor.fontSize" = editor.size;
  "editor.lineHeight" = editor.lineHeight;
  "editor.tabSize" = editor.tabWidth;
  "editor.insertSpaces" = editor.insertSpaces;
  "editor.cursorBlinking" = if editor.cursorBlinking then "blink" else "solid";
  "editor.guides.indentation" = editor.indentGuides;
  "editor.renderWhitespace" = editor.renderWhitespace;
  "editor.bracketPairColorization.enabled" = editor.bracketPairColorization;
  "editor.autoClosingBrackets" = if editor.autoPairBrackets then "languageDefined" else "never";
  "editor.autoClosingQuotes" = if editor.autoPairQuotes then "languageDefined" else "never";
  "editor.lineNumbers" = onOff editor.lineNumbers;
  "editor.wordWrap" = onOff editor.wordWrap;
  "editor.minimap.enabled" = editor.minimap;
  "editor.stickyScroll.enabled" = editor.stickyScroll;
  "editor.inlayHints.enabled" = onOff winc.lsp.inlayHints;
  "editor.formatOnSave" = winc.format.onSave;
  "files.autoSave" = editor.autoSave;
  "files.insertFinalNewline" = winc.files.insertFinalNewline;
  "files.trimTrailingWhitespace" = winc.files.trimTrailingWhitespace;

  "workbench.panel.defaultLocation" = terminal.position;
  "terminal.integrated.fontFamily" = terminal.font;
  "terminal.integrated.fontSize" = terminal.size;
  "terminal.integrated.lineHeight" = terminal.lineHeight;
  "terminal.integrated.copyOnSelection" = terminal.copyOnSelect;
  # The host login shell is already Nu. RSCode 1.151 also reads the macOS
  # profile keys on Linux, so keep the same shell when launched from Bash.
  "terminal.integrated.profiles.linux".Nushell.path = lib.getExe pkgs.nushell;
  "terminal.integrated.defaultProfile.linux" = "Nushell";
  "terminal.integrated.profiles.osx".Nushell.path = lib.getExe pkgs.nushell;
  "terminal.integrated.defaultProfile.osx" = "Nushell";
  "terminal.integrated.commandsToSkipShell" = [ "workbench.view.explorer" ];

  "[nix]" = {
    "editor.tabSize" = 2;
    "editor.defaultFormatter" = "jnoortheen.nix-ide";
  };
  "nix.enableLanguageServer" = true;
  "nix.serverPath" = lib.getExe pkgs.nixd;
  "nix.serverSettings".nixd.formatting.command = [ winc.format.commands.nix ];
  "nushellLanguageServer.nushellExecutablePath" = lib.getExe pkgs.nushell;
  "nushellLanguageServer.trace.server" = "off";
  "nushellLanguageServer.hints.showInferredTypes" = winc.lsp.inlayHints;
  "rust-analyzer.server.path" = rustAnalyzer;
  "tinymist.serverPath" = lib.getExe pkgs.tinymist;
  "glsl-analyzer.path" = lib.getExe' pkgs.glsl_analyzer "glsl_analyzer";
  "verilog.ctags.enabled" = false;
  "verilog.languageServer.veribleVerilogLs.enabled" = true;
  "verilog.languageServer.veribleVerilogLs.path" = lib.getExe' pkgs.verible "verible-verilog-ls";
  "verilog.formatting.verilogHDL.formatter" = "verible-verilog-format";
  "verilog.formatting.veribleVerilogFormatter.path" = lib.getExe' pkgs.verible "verible-verilog-format";
  "vscode-just.lspPath" = lib.getExe pkgs.just-lsp;
  "[python]"."editor.defaultFormatter" = "charliermarsh.ruff";
  "ruff.path" = [ (lib.getExe pkgs.ruff) ];
  "ruff.nativeServer" = "on";
}

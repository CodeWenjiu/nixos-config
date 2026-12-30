{ desktopFont, focusShortcuts }:
let
  # Pane bindings take precedence over global focus commands. RSCode imports
  # these settings without focusShortcuts and keeps both sets of pane keys.
  focusKeys = builtins.concatLists (builtins.attrValues focusShortcuts);
  paneKeys = builtins.filter (key: !(builtins.elem key focusKeys));
  previous = paneKeys [ "alt+left" "alt+up" "alt+shift+h" "alt+shift+k" ];
  next = paneKeys [ "alt+right" "alt+down" "alt+shift+l" "alt+shift+j" ];
in
{
  theme = "dark";
  darkTheme = "noctalia-dark";
  ui = {
    font = desktopFont;
    size = 16;
  };
  editor = {
    font = desktopFont;
    size = 15;
    lineHeight = 1.618;
    tabWidth = 4;
    insertSpaces = true;
    cursorBlinking = false;
    indentGuides = true;
    renderWhitespace = "selection";
    bracketPairColorization = true;
    autoPairBrackets = true;
    autoPairQuotes = true;
    lineNumbers = true;
    wordWrap = false;
    minimap = false;
    stickyScroll = false;
    autoSave = "off";
    openFolderInNewWindow = true;
    openFilesInNewWindow = true;
  };
  tree = {
    previewOnClick = true;
    autoReveal = true;
    showIndentGuides = true;
  };
  files = {
    trimTrailingWhitespace = true;
    insertFinalNewline = true;
  };
  format = {
    onSave = false;
    commands.nix = "nixpkgs-fmt";
  };
  lsp = {
    enabled = true;
    autoStart = true;
    inlayHints = false;
    problems = true;
    commands = {
      nix = "nixd";
      nushell = "nu --lsp";
      rust = "env REQUIRE_FLAKE=1 direnv exec . rust-analyzer";
      glsl = "glsl_analyzer";
      typst = "tinymist";
      verilog = "verible-verilog-ls";
    };
  };
  git.enabled = true;
  plugins.enabled = true;
  terminal = {
    enabled = true;
    position = "bottom";
    shell = "nu";
    font = desktopFont;
    size = 15;
    lineHeight = 1.3;
    copyOnSelect = true;
    applicationPriority = false;
  };

  keyboard.keymap = "vscode";
  keyboard.shortcuts = focusShortcuts // {
    previousPane = previous;
    nextPane = next;
    previousTerminalPane = previous;
    nextTerminalPane = next;
    # Editor-local actions otherwise take precedence over the global pane keys.
    moveLinesUp = [ "ctrl+k alt+up" ];
    moveLinesDown = [ "ctrl+k alt+down" ];
    goBack = [ "ctrl+alt+-" "mouse_back" ];
    goForward = [ "ctrl+alt+shift+-" "mouse_forward" ];
    splitRight = [ "ctrl+\\" "ctrl+k right" ];
    splitDown = [ "ctrl+k down" "ctrl+k ctrl+\\" ];
    selectLastTab = [ "alt+0" ];
    toggleExpandedPane = [ "shift+escape" ];

    terminalPaste = [ "ctrl+v" "ctrl+shift+v" "shift+insert" ];
    clearTerminal = [ "ctrl+shift+l" ];
    toggleOtherTerminalPanel = [ ];
    "page:winc.agent.agent" = [ "ctrl+shift+/" "ctrl+alt+b" ];
    "main:winc.agent.add-selection" = [ "ctrl+shift+." "ctrl+alt+i" ];

    # Ctrl +/- changes editor text size. Reserve keypad +/- for window zoom.
    zoomIn = [ "ctrl+numpad_add" ];
    zoomOut = [ "ctrl+numpad_subtract" ];
    increaseFontSize = [ "ctrl+=" "ctrl+shift+=" ];
    decreaseFontSize = [ "ctrl+-" ];
    resetFontSize = [ "ctrl+0" ];
    openConfigFile = [ "ctrl+alt+," ];
    showOutline = [ "ctrl+shift+b" ];
    showDebugPanel = [ "ctrl+shift+d" ];
    toggleProblems = [ "ctrl+shift+m" ];
    saveWithoutFormatting = [ "ctrl+k s" ];
    toggleComment = [ "ctrl+/" "ctrl+k ctrl+c" ];
    toggleBlockComment = [ "alt+shift+a" "ctrl+k ctrl+/" ];
    addNextOccurrence = [ "ctrl+d" "ctrl+shift+down" ];
    jumpToBracket = [ "ctrl+m" "ctrl+shift+\\" ];
    goToDefinitionBeside = [ "alt+f12" "ctrl+shift+f10" ];
    goToTypeDefinition = [ "ctrl+f12" ];
    goToImplementation = [ "shift+f12" ];
    findReferences = [ "alt+shift+f12" ];
    nextDifference = [ "alt+." "f7" "alt+f5" ];
    previousDifference = [ "alt+," "shift+f7" "shift+alt+f5" ];
  };
}

{ desktopFont }:
let
  zed = builtins.fromJSON (builtins.readFile ./zed-settings.json);
  # Winc cycles panes instead of addressing a spatial neighbour.
  previous = [ "alt+left" "alt+up" "alt+shift+h" "alt+shift+k" ];
  next = [ "alt+right" "alt+down" "alt+shift+l" "alt+shift+j" ];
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
    tabWidth = zed.tab_size;
    insertSpaces = !zed.hard_tabs;
    cursorBlinking = zed.cursor_blink;
    indentGuides = zed.indent_guides.enabled;
    renderWhitespace = zed.show_whitespaces;
    bracketPairColorization = zed.colorize_brackets;
    autoPairBrackets = true;
    autoPairQuotes = true;
    lineNumbers = true;
    wordWrap = false;
    minimap = false;
    stickyScroll = false;
    autoSave = "off";
    openFolderInNewWindow = zed.cli_default_open_behavior == "new_window";
    openFilesInNewWindow = zed.cli_default_open_behavior == "new_window";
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
    shell = zed.terminal.shell.program;
    font = desktopFont;
    size = 15;
    lineHeight = 1.3;
    copyOnSelect = zed.terminal.copy_on_select;
    applicationPriority = false;
  };

  keyboard.keymap = "vscode";
  keyboard.shortcuts = {
    focusFiles = [ "alt+h" ];
    focusTerminal = [ "alt+j" ];
    focusEditor = [ "alt+k" ];
    focusAgentInput = [ "alt+l" ];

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

    # Zed changes the editor font, not the scale of the entire window.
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

{ lib, winc }:
let
  keys = winc.keyboard.shortcuts;
  bind = shortcuts: command: when:
    map (key: { inherit key command; } // lib.optionalAttrs (when != "") { inherit when; }) shortcuts;
  editor = shortcuts: command: bind shortcuts command "editorTextFocus";
  terminal = shortcuts: command: bind shortcuts "workbench.action.terminal.${command}" "terminalFocus";
  # RSCode exposes the active split's index and eight numbered focus commands,
  # but does not register VS Code's focusActiveEditorGroup.
  focusEditor = lib.imap1 (index: ordinal: {
    key = "alt+k";
    command = "workbench.action.focus${ordinal}EditorGroup";
    when = "activeEditorGroupIndex == ${toString index}";
  }) [ "First" "Second" "Third" "Fourth" "Fifth" "Sixth" "Seventh" "Eighth" ];
  changes = shortcuts: direction:
    bind shortcuts "workbench.action.editor.${direction}Change" "editorTextFocus && !textCompareEditorActive"
    ++ bind shortcuts "workbench.action.compareEditor.${direction}Change" "textCompareEditorActive";
in
  bind [ "alt+h" ] "workbench.view.explorer" ""
  ++ bind [ "alt+j" ] "workbench.action.terminal.focus" ""
  ++ focusEditor
  ++ editor keys.previousPane "workbench.action.focusPreviousGroup"
  ++ editor keys.nextPane "workbench.action.focusNextGroup"
  ++ terminal keys.previousTerminalPane "focusPreviousPane"
  ++ terminal keys.nextTerminalPane "focusNextPane"
  ++ terminal keys.terminalPaste "paste"
  ++ terminal keys.clearTerminal "clear"
  ++ bind keys.toggleExpandedPane "workbench.action.toggleMaximizedPanel" "terminalFocus"
  ++ bind keys.toggleExpandedPane "workbench.action.toggleMaximizeEditorGroup" "editorTextFocus && editorPartMultipleEditorGroups"
  ++ editor keys.splitRight "workbench.action.splitEditorRight"
  ++ editor keys.splitDown "workbench.action.splitEditorDown"
  ++ editor keys.selectLastTab "workbench.action.lastEditorInGroup"
  ++ editor keys.moveLinesUp "editor.action.moveLinesUpAction"
  ++ editor keys.moveLinesDown "editor.action.moveLinesDownAction"
  ++ editor keys.increaseFontSize "editor.action.fontZoomIn"
  ++ editor keys.decreaseFontSize "editor.action.fontZoomOut"
  ++ editor keys.resetFontSize "editor.action.fontZoomReset"
  ++ bind keys.openConfigFile "workbench.action.openSettingsJson" ""
  ++ editor keys.showOutline "workbench.action.gotoSymbol"
  ++ bind [ "alt+shift+f" ] "editor.action.formatDocument" "editorTextFocus && editorHasDocumentFormattingProvider && !editorReadonly"
  ++ editor keys.toggleComment "editor.action.commentLine"
  ++ editor keys.toggleBlockComment "editor.action.blockComment"
  ++ editor keys.addNextOccurrence "editor.action.addSelectionToNextFindMatch"
  ++ editor keys.jumpToBracket "editor.action.jumpToBracket"
  ++ editor keys.goToDefinitionBeside "editor.action.revealDefinitionAside"
  ++ editor keys.goToTypeDefinition "editor.action.goToTypeDefinition"
  ++ editor keys.goToImplementation "editor.action.goToImplementation"
  ++ editor keys.findReferences "editor.action.goToReferences"
  ++ editor [ (builtins.head keys.goBack) ] "workbench.action.navigateBack"
  ++ editor [ (builtins.head keys.goForward) ] "workbench.action.navigateForward"
  ++ changes keys.nextDifference "next"
  ++ changes keys.previousDifference "previous"

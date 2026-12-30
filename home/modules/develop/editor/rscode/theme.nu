# Use the same mapping for Noctalia's template and the already-rendered Winc
# palette, so a new install matches the desktop before the next wallpaper change.
export def main [source: path] {
    let c = (open --raw $source | from json | get colors)
    let colors = {
        foreground: $c.text
        focusBorder: $c.accent
        "textLink.foreground": $c.accent
        "textLink.activeForeground": $c.text
        "button.background": $c.accentFill
        "button.foreground": $c.text
        "button.hoverBackground": $c.popup
        "input.background": $c.card
        "badge.background": $c.accentFill
        "badge.foreground": $c.text
        "titleBar.activeBackground": $c.frame
        "titleBar.activeForeground": $c.text
        "activityBar.background": $c.frame
        "activityBar.foreground": $c.accent
        "sideBar.background": $c.card
        "sideBar.foreground": $c.text
        "sideBarSectionHeader.background": $c.frame
        "list.activeSelectionBackground": $c.accentFill
        "list.hoverBackground": $c.popup
        "editorGroupHeader.tabsBackground": $c.frame
        "tab.activeBackground": $c.card
        "tab.activeBorderTop": $c.accent
        "tab.inactiveBackground": $c.frame
        "tab.inactiveForeground": $c.textMuted
        "editor.background": $c.card
        "editor.foreground": $c.text
        "editorCursor.foreground": $c.editor.caret
        "editor.lineHighlightBackground": $c.editor.currentLine
        "editor.selectionBackground": $c.selection
        "editor.inactiveSelectionBackground": $c.editor.selectionInactive
        "editorLineNumber.foreground": $c.gutter.normal
        "editorLineNumber.activeForeground": $c.gutter.current
        "editorIndentGuide.background1": $c.editor.indentGuide
        "editorIndentGuide.activeBackground1": $c.editor.indentGuideActive
        "editor.findMatchBackground": $c.find.current
        "editor.findMatchHighlightBackground": $c.find.match
        "editorWidget.background": $c.popup
        "editorError.foreground": $c.error
        "editorWarning.foreground": $c.warning
        "gitDecoration.addedResourceForeground": $c.git.added
        "gitDecoration.modifiedResourceForeground": $c.git.modified
        "gitDecoration.deletedResourceForeground": $c.git.deleted
        "statusBar.background": $c.frame
        "statusBar.foreground": $c.textMuted
        "statusBar.noFolderBackground": $c.frame
        "statusBar.noFolderForeground": $c.textMuted
        "panel.background": $c.terminal.background
        "terminal.background": $c.terminal.background
        "terminal.foreground": $c.terminal.foreground
        "terminalCursor.foreground": $c.terminal.cursor
        "terminal.selectionBackground": $c.terminal.selection
    }
    let ansi = ($c.ansi | transpose name value | reduce -f {} {|row result|
        $result | insert $"terminal.ansi($row.name | str capitalize)" $row.value
    })
    {
        name: "Noctalia Dark"
        type: dark
        colors: ($colors | merge $ansi)
        tokenColors: [
            {scope: "comment", settings: {foreground: $c.syntax.comment}}
            {scope: "keyword, storage", settings: {foreground: $c.syntax.keyword}}
            {scope: "string", settings: {foreground: $c.syntax.string}}
            {scope: "constant", settings: {foreground: $c.syntax.constant}}
            {scope: "variable", settings: {foreground: $c.syntax.variable}}
            {scope: "entity.name.type, support.type", settings: {foreground: $c.syntax.type}}
            {scope: "entity.name.function, support.function", settings: {foreground: $c.syntax.function}}
            {scope: "entity.name.tag", settings: {foreground: $c.syntax.tag}}
        ]
    } | to json
}

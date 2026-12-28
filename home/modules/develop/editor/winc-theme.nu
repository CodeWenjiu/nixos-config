def convert [s: record] {
  let player = $s.players.0
  let syntax = $s.syntax | items {|key, token| [$key $token.color] } | into record
  let ansi = [black red green yellow blue magenta cyan white] | each {|color|
    [
      [$color ($s | get $"terminal.ansi.($color)")]
      [$"bright($color | str capitalize)" ($s | get $"terminal.ansi.bright_($color)")]
    ]
  } | flatten | into record

  let colors = {
    frame: $s."status_bar.background"
    card: $s."editor.background"
    popup: $s."elevated_surface.background"
    text: $s.text
    textMuted: $s."text.muted"
    textDim: $s."text.placeholder"
    accent: $s."text.accent"
    # Winc uses white labels on solid accent buttons.
    accentFill: ($s."info.background" | str substring 0..6)
    selection: $player.selection
    error: $s.error
    warning: $s.warning
    gutter: {normal: $s."editor.line_number", current: $s."editor.active_line_number"}
    editor: {
      caret: $player.cursor
      currentLine: $s."editor.active_line.background"
      selectionInactive: $s."ghost_element.selected"
      occurrence: $s."editor.document_highlight.read_background"
      matchBrace: $s."editor.document_highlight.write_background"
      indentGuide: $s."editor.indent_guide"
      indentGuideActive: $s."editor.indent_guide_active"
    }
    find: {
      match: $s."search.match_background"
      current: ($s."search.match_background" | str substring 0..6)
      ruler: $s.created
    }
    git: {modified: $s.modified, added: $s.created, deleted: $s.deleted, conflict: $s.conflict}
    diff: {deleted: $s.deleted}
    syntax: {
      ...($syntax | select keyword type string number comment function property variable constant operator tag)
      text: $s."editor.foreground"
      decorator: $syntax."punctuation.special"
      interpolation: $syntax."string.special"
      parameter: $syntax.variable
      namespace: $syntax.type
      builtin: $syntax."variable.special"
      attribute: $syntax.property
      escape: $syntax."string.escape"
      macro: $syntax.function
    }
    terminal: {
      background: $s."terminal.background"
      foreground: $s."terminal.foreground"
      cursor: $player.cursor
      selection: $player.selection
    }
    ansi: $ansi
  }
  for group in ($colors | values) {
    let entries = if ($group | describe -d).type == 'record' { $group | values } else { [$group] }
    for value in $entries {
      if $value !~ '^#[0-9a-fA-F]{6}([0-9a-fA-F]{2})?$' {
        error make {msg: $"Invalid Noctalia color ($value)"}
      }
    }
  }
  {name: 'Noctalia Dark', dark: true, colors: $colors}
}

def main [source: path, target: path] {
  let style = open --raw $source | from json --strict
    | get themes | where name == 'Noctalia Dark' | first | get style
  let data = convert $style | to json --indent 2
  let dir = $target | path dirname
  mkdir $dir
  # Winc watches this directory. Publish only the complete theme.
  let tmp = mktemp -p $dir '.noctalia.XXXXXXXX'
  try {
    ($data + (char newline)) | save --raw --force $tmp
    mv --force $tmp $target
  } finally {
    rm --force $tmp
  }
}

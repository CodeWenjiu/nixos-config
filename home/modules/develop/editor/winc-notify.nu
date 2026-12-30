# Winc runs the local ACP client in the project directory.
def windows [owner: int] {
  ^niri msg -j windows | from json | where {|w| $w.app_id == 'winc' and $w.pid == $owner }
}

def main [owner: int, winc: string] {
  let root = $env.PWD
  let name = ($root | path basename)
  let candidates = try { windows $owner } catch { [] }
  let matches = ($candidates | where {|w|
    $w.title == $name or (($w.title | default '') | str starts-with $"($name) — ")
  })
  let action = (^notify-send -e -a Winc -n winc -c winc.acp.completed
    -h string:desktop-entry:winc -h boolean:suppress-sound:true
    -A 'default=返回 Winc' -- $"($name) · 任务完成" '点击返回项目窗口' | complete)
  if $action.exit_code != 0 or ($action.stdout | str trim) != 'default' { return }

  # Do not retarget a click if the original window closed while the toast was up.
  let live = (windows $owner)
  if ($matches | length) == 1 {
    let target = $matches.0
    if ($live | any {|w| $w.id == $target.id and $w.title == $target.title }) {
      ^niri msg action focus-window --id $target.id
    }
  } else if ($live | is-not-empty) {
    # For aliases and duplicate basenames, Winc resolves the full path. Niri
    # supplies the Wayland activation token that lets it raise the existing window.
    ^niri msg action spawn -- $winc -- $root
  }
}

# Keep Firefox's own shortcut files writable and preserve unrelated bindings.
def configure [file: string, initial: record, edit: closure] {
    if ($file | path type) not-in [null "file"] { return }
    let exists = ($file | path exists)
    let original = if $exists { open --raw $file | from json --strict } else { $initial }
    let settings = (do $edit $original)
    if $settings == $original { return }
    let output = ($settings | to json --raw)
    if ($output | from json --strict) != $settings { error make {msg: "Cannot preserve Firefox settings"} }
    if $exists and not ($"($file).before-nix" | path exists) { cp -n $file $"($file).before-nix" }
    let tmp = (mktemp -p ($file | path dirname) 'firefox-keys.XXXXXXXX')
    $output | save --force --raw $tmp
    mv -f $tmp $file
}

def tab-keys [original: record, addon: string] {
    if $original.version? != 3 { error make {msg: "Unknown Firefox extension settings format"} }
    mut settings = $original
    for binding in [
        {command: navigate-tab-right, shortcut: "Alt+Shift+J"}
        {command: navigate-tab-left, shortcut: "Alt+Shift+K"}
    ] {
        let path = ([commands $binding.command precedenceList] | into cell-path)
        let entries = ($settings | get -o $path | default [])
        let updated = if ($entries | any {|e| $e.id == $addon }) {
            $entries | each {|e|
                if $e.id == $addon { $e | upsert value.shortcut $binding.shortcut } else { $e }
            }
        } else {
            # The policy may install vi-tabs only on the next browser start.
            $entries | append {id: $addon, installDate: 0, enabled: true, value: {shortcut: $binding.shortcut}}
        }
        $settings = ($settings | upsert $path $updated)
    }
    $settings
}

def main [profile: string, addon: string] {
    # Keep Ctrl+L and the global Ctrl+Shift+T restore command intact.
    configure ($profile | path join customKeys.json) {} {|keys|
        $keys
        | upsert focusURLBar2 {modifiers: "alt,shift", key: "L"}
        | upsert key_copyTabURL {modifiers: "alt,shift", key: "C"}
        | upsert key_undoCloseTab {modifiers: "alt,shift", key: "U"}
    }
    configure ($profile | path join extension-settings.json) {version: 3} {|settings|
        tab-keys $settings $addon
    }
}

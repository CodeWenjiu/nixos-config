use theme.nu

# Keep settings writable for the GUI. Never put the user's JSONC (which may
# contain credentials) in the Nix store, or replace a symlink or invalid file.
def configure [file: path, managed: any] {
    let exists = ($file | path exists)
    if ($file | path type) not-in [null "file"] { return }
    let bindings = (($managed | describe) =~ '^(list|table)')
    let raw = if $exists { open --raw $file } else if $bindings { '[]' } else { '{}' }
    let old = (try { $raw | from json } catch { null })
    let expected = if $bindings { '^(list|table)' } else { '^record' }
    if ($old | describe) !~ $expected {
        print -e $"Skipping invalid RSCode config: ($file)"
        return
    }
    let updated = if $bindings {
        # RSCode resolves later bindings first. Leave personal overrides last.
        $managed | append ($old | where {|binding| $binding not-in $managed })
    } else {
        let merged = ($old | merge deep --strategy overwrite $managed)
        let skip = 'terminal.integrated.commandsToSkipShell'
        if $skip in $managed {
            $merged | update $skip (($old | get -o $skip | default []) | append ($managed | get $skip) | uniq)
        } else { $merged }
    }
    if $old == $updated { return }
    let output = ($updated | to json --indent 4)
    if ($output | from json --strict) != $updated { return }
    if $exists {
        if (open --raw $file) != $raw { return }
        let backup = $"($file).before-nix"
        if not ($backup | path exists) { cp -n $file $backup }
    }
    let tmp = (mktemp -p ($file | path dirname) 'rscode.XXXXXXXX')
    $output | save --raw --force $tmp
    mv -f $tmp $file
}

def main [profile_path: path, editor: path] {
    let profile = (open --raw $profile_path | from json --strict)
    let root = ($env.HOME | path join .rscode)
    let user = ($root | path join User)
    mkdir $user
    configure ($user | path join settings.json) $profile.settings
    configure ($user | path join keybindings.json) $profile.keybindings
    configure ($root | path join argv.json) {locale: zh-cn}

    # Use the CLI so an existing extensions.json is updated too. Nix supplies
    # offline installers, while existing copies and later GUI updates win.
    let installed = (^$editor --list-extensions | lines | str lowercase)
    let args = ($profile.extensions | transpose id vsix
        | where {|ext| $ext.id not-in $installed }
        | each {|ext| ["--install-extension" $ext.vsix] } | flatten)
    if ($args | is-not-empty) { ^$editor ...$args }

    # The GUI resolves the locale before scanning extensions. The CLI installs
    # the VSIX without populating languagepacks.json, so seed the translation
    # paths for the first launch. RSCode fills in the remaining cache metadata.
    let pack = (^$editor --locate-extension ms-ceintl.vscode-language-pack-zh-hans | str trim)
    let zh = (open ($pack | path join package.json) | get contributes.localizations
        | where languageId == "zh-cn" | first)
    let translations = ($zh.translations | select id path
        | update path {|entry| $pack | path join $entry.path }
        | transpose --header-row --ignore-titles --as-record)
    configure ($root | path join languagepacks.json) {zh-cn: {translations: $translations}}

    let config = ($env.XDG_CONFIG_HOME? | default ($env.HOME | path join .config))
    let palette = ($config | path join winc themes noctalia-dark.json)
    let target = ($root | path join $profile.themePath)
    if ($palette | path exists) and ($target | path type) == 'file' {
        let rendered = (theme $palette)
        if (open --raw $target) != $rendered {
            $rendered | save --raw --force $target
        }
    }
}

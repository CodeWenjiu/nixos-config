# Noctalia loads GUI state after config.toml. Keep the bar layout and fonts
# in Home Manager while preserving unrelated GUI settings and accounts.
def main [file: string] {
    if ($file | path type) != 'file' { return }
    let raw = (open --raw $file)
    let state = ($raw | from toml)
    mut kept = ($state | reject -o bar.main.font_family bar.main.start bar.main.end bar.main.layer shell.font_family)
    # GUI overrides replace the whole enabled list. Preserve the user's other
    # plugins and enable the Nix-managed inbox next to the notifications widget.
    let enabled = $state.plugins?.enabled?
    if $enabled != null and "wenjiu/mail" not-in $enabled {
        $kept = ($kept | update plugins.enabled ($enabled | append "wenjiu/mail"))
    }
    # Drop only retired app templates from the GUI overrides.
    let builtin = ($state.theme?.templates?.builtin_ids? | default [])
    if "cava" in $builtin {
        $kept = ($kept | update theme.templates.builtin_ids ($builtin | where $it != "cava"))
    }
    let community = ($state.theme?.templates?.community_ids? | default [])
    let active = ($community | where $it not-in ["zed" "vscode"])
    if $active != $community {
        $kept = ($kept | update theme.templates.community_ids $active)
    }
    # Retire only the two unconfigured plugin placeholders from the old export.
    if $state.widget?.cat? == {type: "noctalia/bongocat:cat"} {
        $kept = ($kept | reject widget.cat)
    }
    if $state.widget?.wallhaven? == {type: "noctalia/wallhaven:wallhaven"} {
        $kept = ($kept | reject widget.wallhaven)
    }
    if $kept == $state { return }

    # Avoid writing an unrepresentable value or racing a GUI save.
    let output = ($kept | to toml)
    if ($output | from toml) != $kept or (open --raw $file) != $raw {
        error make {msg: "Noctalia settings changed during migration, skipping"}
    }

    let backup = $"($file).before-nix"
    if not ($backup | path exists) { cp -n $file $backup }
    let tmp = (mktemp -p ($file | path dirname) 'settings.XXXXXXXX')
    $output | save -f --raw $tmp
    mv -f $tmp $file
}

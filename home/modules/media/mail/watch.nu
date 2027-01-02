# Carillon rejects client-only fields such as email, smtp and imap.sort.
def main [source: path, destination: path, refresh?: string] {
    let config = (open $source)
    mut watchers = {}
    for entry in ($config.accounts? | default {} | transpose name account) {
        let a = $entry.account
        if $a.imap? == null { continue }
        let imap = ($a.imap | select -o server starttls sasl sasl-ir id tls proxy alpn | compact)
        let inbox = ($a.mailbox?.alias?.inbox? | default $config.mailbox?.alias?.inbox? | default "INBOX")
        let notify = {
            summary: ($entry.name + ' · 新邮件 · $sender')
            body: '${subject:-（无主题）}'
        }
        let hooks = if $refresh == null {
            {on-message-add: {notify: $notify}}
        } else {
            # Pass a mail-add account name as a literal argv element. For
            # custom names outside that alphabet, request a full refresh.
            let hook = {|event|
                if $entry.name =~ '^[\p{L}\p{N}][\p{L}\p{N}_-]*$' {
                    [$refresh $event $entry.name]
                } else { [$refresh] }
            }
            {
                on-message-add: {command: (do $hook add), notify: $notify}
                on-message-remove: {command: (do $hook remove)}
                on-flag-add: {command: (do $hook flag-add), flags: [Seen Flagged]}
                on-flag-remove: {command: (do $hook flag-remove), flags: [Seen Flagged]}
            }
        }
        $watchers = ($watchers | insert $entry.name {
            default: ($a.default? | default false)
            ...($a | select -o proxy | compact)
            imap: ($imap | merge {
                mailbox: $inbox
                watch: {idle: {timeout: "10m"}}
                hooks: $hooks
            })
        })
    }
    # ExecCondition skips the service when there are no IMAP accounts.
    if ($watchers | is-empty) { exit 1 }
    {accounts: $watchers} | to toml | save -f --raw $destination
}

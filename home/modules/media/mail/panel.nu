# The panel only receives JSON. Discard backend diagnostics, which can contain
# private server, account and message details.
def query [command: list, args: list = []] {
    let result = (^himalaya ...$command --json ...$args | complete)
    if $result.exit_code != 0 { error make {msg: "邮箱操作失败"} }
    # The message schema encodes attachment bytes as JSON integer arrays.
    # Keep those opaque so Nu never allocates a Value for every binary byte.
    let json = if $command == [message read] {
        $result.stdout | str replace -ar '"(?:Binary|InlineBinary)":\[[0-9,]+\]' '"Binary":[]'
    } else { $result.stdout }
    $json | from json
}

def imap-inbox [name: string, settings: record] {
    # IMAP commands expect the server's actual mailbox name, not a role.
    let local = ($settings.accounts | get $name)
    $local.mailbox?.alias?.inbox? | default $settings.mailbox?.alias?.inbox? | default "INBOX"
}

def inbox-status [account: record, settings: record] {
    let name = $account.name
    if "imap" in $account.backends {
        let mailbox = (imap-inbox $name $settings)
        let status = (query [imap status] [-a $name -- $mailbox])
        return {unread: $status.unseen?, validity: ($status.uid_validity? | default "" | into string)}
    }
    if "maildir" in $account.backends {
        # Maildir has no mailbox counters. Page through unread envelopes only.
        mut total = 0
        loop {
            let page = (($total // 500) + 1 | into string)
            let size = ((query [envelope search] [-a $name -s "500" -p $page "not flag seen"]).envelopes | length)
            $total += $size
            if $size < 500 { return {unread: $total, validity: ""} }
        }
    }
    let inbox = ((query [mailbox list] [-a $name --counts]).mailboxes | where role == "inbox" | first)
    {unread: $inbox.unread, validity: ""}
}

def header [value: string] {
    $value | ansi strip | str replace -ar '\s+' ' ' | str trim | str substring -g 0..<512
}

# Generic envelope search may sort every unread message on the client.
# Ask for UIDs first and fetch at most one page of headers, never bodies.
def imap-unread [name: string, mailbox: string] {
    let hits = (query [imap search] [-a $name -m $mailbox --unseen])
    let ids = ($hits.ids | each {|hit| $hit.id } | sort -r | first 20 | into string | str join ",")
    if $ids == "" { return [] }
    let page = (query [imap fetch] [-a $name -m $mailbox --flags --envelope --internal-date -- $ids])
    $page.messages | each {|m|
        let flags = ($m.flags | each {|flag| $flag | str replace '\' '' | str lowercase })
        if "seen" in $flags or $m.uid? == null { return null }
        let date = (try { $m.envelope.date | into datetime } catch { $m.internal_date? })
        {
            id: $m.uid
            flags: ($flags | each {|flag| {iana: $flag} })
            date: $date
            from: [{name: ($m.envelope.from.0? | default "")}]
            subject: $m.envelope.subject?
        }
    }
}

def list-inbox [name: string, filter: string, size: int = 20, imapMailbox?: string] {
    let rows = if $filter == "unread" and $imapMailbox != null {
        imap-unread $name $imapMailbox
    } else if $filter == "unread" {
        (query [envelope search] [-a $name -s "20" "not flag seen order by date desc"]).envelopes
    } else {
        (query [envelope list] [-a $name -s ($size | into string)]).envelopes
    }
    $rows | each {|mail|
        let sender = $mail.from.0?
        let flags = ($mail.flags | each {|flag| $flag.iana? })
        let date = (if $mail.date? != null { $mail.date | into datetime | date to-timezone local })
        {
            account: $name
            id: ($mail.id | into string)
            unread: ("seen" not-in $flags)
            starred: ("flagged" in $flags)
            date: (if $date != null { $date | format date "%m-%d %H:%M" } else { "" })
            stamp: (if $date != null { $date | format date "%s" | into int } else { 0 })
            from: (header ($sender.name? | default $sender.email? | default ""))
            address: (header ($sender.email? | default ""))
            subject: (header ($mail.subject? | default ""))
        }
    }
}

def sync-inbox [name: string, status: record, args: list] {
    # Carillon supplies IMAP UIDs. Keep Himalaya's structured sender addresses
    # and only merge a short page if it matches the entire arrival batch.
    let added = ($args.2? | default "")
    if $status.validity != "" and $status.validity == $args.1? and $added =~ '^[1-9][0-9]{0,9}(,[1-9][0-9]{0,9}){0,19}$' {
        let ids = ($added | split row "," | uniq | sort)
        let page = (try { list-inbox $name all ($ids | length) | collect } catch { [] })
        if ($page | each {|m| $m.id } | sort) == $ids {
            return {delta: true, messages: ($page | sort-by -r stamp)}
        }
    }

    # Searching a large mailbox can take longer than the whole sync timeout.
    # The service fetches older unread envelopes separately when needed.
    let recent = (list-inbox $name all)
    {delta: false, messages: ($recent | sort-by -r stamp)}
}

# Render only text. Never ask a browser to interpret the message or retrieve
# embedded resources. Prefer text/plain even when HTML appears first.
def html-text [] {
    $in
    | str replace -ar '(?is)<!--.*?-->|<head\b.*?</head\s*>|<style\b.*?</style\s*>|<script\b.*?</script\s*>' ''
    | str replace -ar '(?i)<(?:br|/p|/div|/li|/tr|/h[1-6])\b[^>]*>' "\n"
    | str replace -ar '<[^>]*>' ''
    | str replace -ar '&(?:nbsp|#160);' ' '
    | str replace -a '&lt;' '<' | str replace -a '&gt;' '>'
    | str replace -a '&quot;' '"' | str replace -ar '&(?:apos|#39);' "'"
    | str replace -a '&amp;' '&'
    | str replace -ar '\n\s*\n' "\n\n"
}

def preview [name: string, id: string] {
    # Himalaya 2.2.1 leaves flags untouched unless --seen is supplied.
    let msg = (query [message read] [-a $name -- $id])
    let plain = ($msg.text_body | each {|n| ($msg.parts | get $n).body.Text? } | str join "\n" | str trim)
    let body = if $plain != "" { $plain } else {
        $msg.html_body | each {|n| ($msg.parts | get $n).body.Html? } | str join "\n" | html-text | str trim
    }
    let text = ($body | ansi strip | str replace -a "\r" "")
    {
        text: ($text | str substring -g 0..<32000)
        truncated: (($text | str length -g) > 32000)
        attachments: ($msg.attachments | length)
    }
}

def dispatch [action: string, args: list] {
    let path = (($env.XDG_CONFIG_HOME? | default ($env.HOME | path join ".config")) | path join himalaya config.toml)
    let settings = if ($path | path exists) { open $path } else { {} }
    $env.HIMALAYA_CONFIG = $path
    if $action in [counts list sync] {
        let accounts = if ($settings.accounts? | is-empty) { [] } else { (query [account list]).accounts }
        if $action in [counts sync] {
            let selected = ($accounts | where {|a| $args.0? == null or $a.name == $args.0 })
            return {accounts: ($selected | par-each --threads 4 --keep-order {|a|
                let status = (try { inbox-status $a $settings } catch { {unread: null, validity: ""} })
                let summary = {name: $a.name, unread: $status.unread, error: ($status.unread == null)}
                if $action == "counts" { $summary } else {
                    let page = (try { sync-inbox $a.name $status $args } catch { {delta: false, messages: null} })
                    {...$summary, validity: $status.validity, ...$page}
                }
            })}
        }

        let filter = $args.0
        if $filter not-in [all unread] { error make {msg: "未知筛选条件"} }
        let batches = ($accounts | where {|a| $args.1? == null or $a.name == $args.1 }
            | par-each --threads 4 --keep-order {|a|
                let messages = (try {
                    let mailbox = if "imap" in $a.backends { imap-inbox $a.name $settings }
                    list-inbox $a.name $filter 20 $mailbox | collect
                } catch { null })
                {name: $a.name, messages: $messages}
            })
        return {
            messages: ($batches | each {|a| $a.messages } | flatten | sort-by -r stamp | first 20)
            failed: ($batches | where messages == null | each {|a| $a.name })
        }
    }

    let name = $args.0
    let id = $args.1
    if $name not-in ($settings.accounts | columns) or $id == "" { error make {msg: "无效的邮件"} }
    if $action == "read" { return (preview $name $id) }
    if $action in [seen unseen star unstar] {
        let change = if $action in [seen star] { "add" } else { "remove" }
        let flag = if $action in [seen unseen] { "seen" } else { "flagged" }
        query [flag $change] [-a $name --flag $flag -- $id] | ignore
    } else if $action in [archive trash] {
        # Always move. The separate delete command could permanently expunge.
        query [message move] [-a $name --from inbox --to $action -- $id] | ignore
    } else {
        error make {msg: "未知操作"}
    }
    {ok: true}
}

def main [action: string, ...args: string] {
    try {
        dispatch $action $args | to json -r
    } catch {
        print '{"ok":false}'
        exit 1
    }
}

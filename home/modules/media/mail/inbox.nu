# List the most recent messages across accounts, retaining each account's own IDs.
def mail-inbox [limit: int = 20] {
    if $limit < 1 { error make {msg: "邮件数量必须大于 0"} }
    let accounts = (^himalaya account list --json | from json | get accounts)
    $accounts | par-each --threads 4 {|account|
        let result = (^himalaya envelope list -a $account.name -s $limit --json | complete)
        if $result.exit_code != 0 {
            print -e $"($account.name) 收取失败，请运行 himalaya account check -a ($account.name)"
            return []
        }
        $result.stdout | from json | get envelopes | each {|mail|
            let sender = $mail.from.0?
            {
                account: $account.name
                id: $mail.id
                unread: (not ($mail.flags | any {|flag| $flag.iana? == "seen" }))
                date: (if $mail.date? != null { $mail.date | into datetime })
                from: ($sender.name? | default $sender.email? | default "" | ansi strip)
                subject: ($mail.subject | ansi strip)
            }
        }
    } | flatten | sort-by -r date | first $limit
}

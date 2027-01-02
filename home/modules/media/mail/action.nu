# Keep message text out of argv and use the same account and recipients after
# review. Himalaya adds the reply threading headers and the account signature.
def draft [action: string, account: string, id: string, ask: closure] {
    let args = if $account == "" { [] } else { [$"--account=($account)"] }
    let command = if $action == "reply" {
        [message reply --posting-style none ...$args]
    } else {
        [message compose ...$args]
    }
    let headers = if $action == "compose" {
        let to = (do $ask "收件人 " | str trim)
        if $to == "" { return "已取消" }
        let subject = (do $ask "主题 ")
        if $to =~ '[\p{Cc}\p{Cf}]' or $subject =~ '[\p{Cc}\p{Cf}]' {
            error make {msg: "收件人和主题必须为单行文本"}
        }
        [$"--to=($to)" $"--subject=($subject)"]
    } else { [] }
    let source = if $action == "reply" { [-- $id] } else { [] }
    let body = (do $ask "正文（Alt+Enter 换行，Enter 预览） ")
    if ($body | str trim | is-empty) { return "已取消" }

    let preview = ($body | ^himalaya ...$command ...$headers --json ...$source | complete)
    if $preview.exit_code != 0 { error make {msg: "无法生成草稿，请检查账户和收件人"} }
    let fields = ($preview.stdout | from json)
    let from = ($fields.from? | default $account)
    let subject = ($fields.subject? | default "")
    if ($fields.to | is-empty) or not ($fields.cc ++ $fields.bcc | is-empty) or (
        [$from $subject ...$fields.to] | any {|v| $v =~ '[\p{Cc}\p{Cf}]' }
    ) {
        error make {msg: "无法安全确认信头，请用 Himalaya 手动处理"}
    }
    print $"发件人  ($from)" $"收件人  ($fields.to | str join ', ')" $"主题    ($subject)"
    print "" ($body | ansi strip) ""
    if (do $ask "确认发送？输入 send 发送，直接回车取消 ") != "send" { return "已取消" }
    let targets = ($fields.to | each {|address| $"--to=($address)" })
    let sent = ($body | ^himalaya ...$command ...$targets $"--subject=($subject)" --send ...$source | complete)
    if $sent.exit_code != 0 { error make {msg: "未能确认发送成功，请先检查发件箱再重试"} }
    "已发送"
}

def attachments [account: string, id: string, ask: closure] {
    let parts = (^himalaya attachment list -a $account --json -- $id | from json | get attachments)
    if ($parts | is-empty) { return "这封邮件没有附件" }
    for part in $parts {
        let name = ($part.filename? | default "未命名")
        if $part.id !~ '^[0-9]+$' or $name in ["." ".."] or $name =~ '[/\\\p{Cc}\p{Cf}]' {
            error make {msg: "附件含有不安全的文件名，已取消下载"}
        }
        print $"[($part.id)] ($name)  ($part.size | into filesize)"
    }
    let choice = (do $ask "输入附件编号或 all 下载全部，直接回车取消 " | str trim)
    if $choice == "" { return "已取消" }
    if $choice != "all" and $choice not-in $parts.id { error make {msg: "附件编号无效"} }
    let ids = if $choice == "all" { $parts.id } else { [$choice] }
    let root = ($env.XDG_DOWNLOAD_DIR? | default ($env.HOME | path join Downloads))
    mkdir $root
    let dir = (mktemp -d -p $root 'mail-XXXXXXXX')
    let saved = (^himalaya attachment download -a $account --dir $dir -- $id ...$ids | complete)
    if $saved.exit_code != 0 { error make {msg: $"下载未完成，请检查 ($dir)"} }
    $"附件已保存到 ($dir)"
}

def mail-action [action: string, account: string, id: string, ask: closure] {
    if $action != "compose" and ($account == "" or $id == "") {
        error make {msg: "请指定账户和邮件 ID"}
    }
    match $action {
        "compose" | "reply" => { draft $action $account $id $ask }
        "attachments" => { attachments $account $id $ask }
        _ => { error make {msg: "未知操作"} }
    }
}

def main [action: string, account: string = "", id: string = ""] {
    let failed = try {
        print (mail-action $action $account $id {|prompt| input --reedline $prompt })
        false
    } catch {|err|
        print -e $err.msg
        true
    }
    input "按回车关闭 " | ignore
    if $failed { exit 1 }
}

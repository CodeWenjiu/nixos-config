# Add a local IMAP/SMTP account. Only secret-tool reads the app password.
def main [
    name: string
    address?: string
    --imap: string     # IMAP host, implicit TLS on port 993
    --smtp: string     # SMTP host, implicit TLS on port 465
    --starttls         # Use SMTP with STARTTLS on port 587
] {
    if $name !~ '^[\p{L}\p{N}][\p{L}\p{N}_-]*$' {
        error make {msg: "账户名请使用字母、数字、下划线或连字符"}
    }
    let dir = ($env.XDG_CONFIG_HOME? | default ($env.HOME | path join .config) | path join himalaya)
    let file = ($dir | path join config.toml)
    if ($file | path type) == symlink { error make {msg: $"拒绝覆盖符号链接 ($file)"} }
    let raw = if ($file | path exists) { open --raw $file } else { "" }
    let accounts = ($raw | from toml | get -o accounts | default {})
    if $name in $accounts { error make {msg: $"账户 ($name) 已存在，请检查 ($file)"} }

    let email = (if $address == null { input "邮箱地址 " } else { $address } | str trim)
    if $email !~ '^[^@\s]+@[^@\s]+$' { error make {msg: "邮箱地址无效"} }
    let domain = ($email | split row @ | last | str lowercase)
    let provider = match $domain {
        "qq.com" | "foxmail.com" => "qq.com"
        "gmail.com" | "163.com" | "126.com" => $domain
        _ => null
    }
    if $provider == null and ($imap == null or $smtp == null) {
        error make {msg: "请用 --imap 和 --smtp 指定服务器。仅支持 OAuth 的邮箱需要单独配置令牌命令。"}
    }
    let incoming = ($imap | default $"imap.($provider)")
    let outgoing = ($smtp | default $"smtp.($provider)")
    if ([$incoming $outgoing] | any {|host| $host !~ '^[a-zA-Z0-9.-]+$' }) {
        error make {msg: "服务器请只填主机名"}
    }

    let key = [service himalaya account $name]
    let auth = {username: $email, password: {command: [secret-tool lookup ...$key]}}
    mut imap_config = {server: $"imaps://($incoming):993", sasl: {plain: $auth}}
    if $provider in [qq.com 163.com 126.com] {
        $imap_config.id = {auto: true, fields: {name: true, version: true}}
    }
    if $provider in [163.com 126.com] { $imap_config.sasl-ir = false }
    let smtp_config = if $starttls {
        {server: $"smtp://($outgoing):587", starttls: true}
    } else {
        {server: $"smtps://($outgoing):465"}
    }
    let account = {
        default: ($accounts | is-empty)
        email: $email
        imap: $imap_config
        smtp: ($smtp_config | insert sasl {login: $auth})
    }

    # Append a new section without reformatting existing accounts or comments.
    mkdir $dir
    let tmp = (mktemp -p $dir 'mail.XXXXXXXX')
    try {
        let section = ({accounts: {($name): $account}} | to toml)
        [$raw $section] | str join (char nl) | save -f --raw $tmp
        ^himalaya -c $tmp account list --json | ignore
        print $"($name) · ($incoming) / ($outgoing)  请在密钥环提示中输入邮箱授权码或应用专用密码"
        ^secret-tool store $"--label=Himalaya · ($name)" ...$key
        let current = if ($file | path exists) { open --raw $file } else { "" }
        if $current != $raw { error make {msg: "邮箱配置已变更，请重新添加"} }
        mv -f $tmp $file
    } catch {|err|
        if ($tmp | path exists) { rm $tmp }
        error make {msg: $err.msg}
    }
    ^systemctl --user restart carillon.service
    print $"已添加 ($name)。运行 himalaya account check -a ($name) 验证收发连接。"
}

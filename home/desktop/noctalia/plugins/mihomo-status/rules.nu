# Mihomo exposes a single unpaginated rules endpoint. Preserve its zero-based
# indices through filtering and pass just one page back to Noctalia.
def main [url: string, search: string, offset: int, limit: int] {
  let managed = (open ($env.FILE_PWD | path join managed.json)
    | each {|line|
      let fields = ($line | split row ",")
      let kind = ($fields.0 | str lowercase | str replace --all "-" "" | str replace "ipcidr6" "ipcidr")
      [$kind $fields.1 $fields.2]
    })
  let all = (^curl -fsS --noproxy '*' --max-time 5 $url | from json | get rules)
  let term = ($search | str substring 2.. | str trim)
  let matches = if $term == "" {
    $all
  } else {
    $all | where {|r| $"($r.type) ($r.payload) ($r.proxy)" | str contains -i $term }
  }
  let total = ($matches | length)
  let start = if $offset >= $total { 0 } else { $offset }
  let rows = ($matches | skip $start | first $limit | each {|r|
    let key = [($r.type | str lowercase | str replace --all "-" "") $r.payload $r.proxy]
    {
      index: $r.index, type: $r.type, payload: $r.payload, proxy: $r.proxy
      managed: ($key in $managed)
      disabled: $r.extra?.disabled?, hits: $r.extra?.hitCount?
    }
  })
  {total: $total, offset: $start, rows: $rows} | to json -r
}

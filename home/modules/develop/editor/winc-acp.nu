def event-for [line: string] {
  # Avoid parsing streamed text and large image messages.
  if $line !~ 'request_permission|stopReason' { return }
  let msg = try { $line | from json --strict } catch { return }
  match $msg {
    {error: _} => null
    {id: $id, method: 'session/request_permission'} if $id != null => 'permission'
    {id: $id, result: {stopReason: 'end_turn'}} if $id != null => 'completion'
    _ => null
  }
}

def --wrapped main [plugin: int, permission: string, completion: string, agent: string, ...args: string] {
  # The parent of winc-agent owns the windows. Several windows may share its PID.
  let owner = try {
    open --raw $"/proc/($plugin)/status" | parse -r '(?m)^PPid:\s+(?<pid>\d+)' | get 0.pid | into int
  } catch { 0 }
  # Forward the original bytes. Never give the helpers the agent's input or output.
  ^$agent ...$args | tee {
    lines | each {|line|
      match (event-for $line) {
        'permission' => { try { '' | ^$permission o+e> /dev/null } }
        'completion' => { try { '' | ^$completion $owner o+e> /dev/null } }
        _ => null
      }
    } | ignore
  }
}

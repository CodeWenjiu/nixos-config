def sound-for [line: string] {
  # Avoid parsing streamed text and large image messages.
  if $line !~ 'request_permission|stopReason' { return }
  let msg = try { $line | from json --strict } catch { return }
  match $msg {
    {error: _} => null
    {id: $id, method: 'session/request_permission'} if $id != null => 'message.oga'
    {id: $id, result: {stopReason: 'end_turn'}} if $id != null => 'end-turn.wav'
    _ => null
  }
}

def --wrapped main [timeout: string, player: string, sounds: string, agent: string, ...args: string] {
  # tee forwards the original bytes while its worker plays sounds in order.
  ^$agent ...$args | tee {
    lines | each {|line|
      let sound = sound-for $line
      if $sound != null {
        # Keep the player off the agent's stdin and stdout.
        let file = $sounds | path join $sound
        try { '' | ^$timeout 5 $player --media-role Notification $file o+e> /dev/null }
      }
    } | ignore
  }
}

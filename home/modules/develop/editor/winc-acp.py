"""Forward an ACP agent's output unchanged and play Winc notification sounds."""

import json
import subprocess
import sys
from concurrent.futures import ThreadPoolExecutor


def sound_for(line):
    # Skip decoding streamed text, images and tool output in the common case.
    if b"request_permission" not in line and b"stopReason" not in line:
        return None
    try:
        msg = json.loads(line)
    except (ValueError, RecursionError):
        return None
    if not isinstance(msg, dict) or msg.get("id") is None or "error" in msg:
        return None
    if msg.get("method") == "session/request_permission":
        return "message.oga"
    result = msg.get("result")
    if isinstance(result, dict) and result.get("stopReason") == "end_turn":
        return "complete.oga"


def play(player, sound):
    # Never let the player read ACP input, write protocol data or stall a turn.
    try:
        subprocess.run(
            [player, "--media-role", "Notification", sound],
            stdin=subprocess.DEVNULL,
            stdout=subprocess.DEVNULL,
            stderr=subprocess.DEVNULL,
            timeout=5,
        )
    except (OSError, subprocess.TimeoutExpired):
        pass


def main(player, sounds, *command):
    # Winc owns the process group. The agent inherits stdin and stderr directly.
    with ThreadPoolExecutor(max_workers=1) as audio, subprocess.Popen(
        command, stdout=subprocess.PIPE
    ) as agent:
        for line in agent.stdout:
            sys.stdout.buffer.write(line)
            sys.stdout.buffer.flush()
            sound = sound_for(line)
            if sound:
                audio.submit(play, player, f"{sounds}/{sound}")
        return agent.wait()


if __name__ == "__main__":
    sys.exit(main(*sys.argv[1:]))

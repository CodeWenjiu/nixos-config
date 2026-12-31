use std::process::{Command, Stdio};
use std::{env, thread};

use serde_json::Value;

use crate::{acp::AcpError, agents, state::State};

// The built-in Codex entry resolves to an absolute path. Custom entries
// usually use the bare command. Leave remote and cached agents alone.
pub fn project(state: &State) -> Option<String> {
    let workspace = state.workspace.as_ref()?;
    let program = &state.launch.as_ref()?.program;
    if workspace.host.is_some() {
        return None;
    }
    ["codex-acp", "acp-notify"]
        .iter()
        .any(|name| program == name || program == &agents::found(name))
        .then(|| workspace.path.clone())
}

// Called under the chat lock, before end_turn clears stop_sent and send_next
// removes the next message. Even a paused queue is still unfinished work.
pub fn completion(state: &State, result: &Result<Value, AcpError>) -> Option<String> {
    if !state.queue.is_empty() || state.stop_sent.is_some() {
        return None;
    }
    let reply = result.as_ref().ok()?;
    if reply["stopReason"] != "end_turn" {
        return None;
    }
    project(state)
}

pub fn send(project: String, event: &'static str) {
    let Some(helper) = env::var_os("WINC_AGENT_NOTIFY") else {
        return;
    };
    thread::spawn(move || {
        let _ = Command::new(helper)
            .arg(event)
            .current_dir(project)
            .stdin(Stdio::null())
            .stdout(Stdio::null())
            .stderr(Stdio::null())
            .status();
    });
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::{acp::Launch, state::Workspace};
    use serde_json::json;

    fn chat(program: &str) -> State {
        let mut state = State::new();
        state.workspace = Some(Workspace::local("/test project"));
        state.launch = Some(Launch {
            program: program.into(),
            args: vec![],
            env: vec![],
            input: String::new(),
        });
        state
    }

    #[test]
    fn notify_once_per_chat_when_its_last_message_finishes() {
        let mut state = chat("codex-acp");
        let success = Ok(json!({"stopReason": "end_turn"}));
        state.enqueue("second".into(), vec![], vec![]);
        state.enqueue("third".into(), vec![], vec![]);
        assert!(completion(&state, &success).is_none());
        assert!(completion(&chat("acp-notify"), &success).is_some());
        state.next_queued().unwrap();
        assert!(completion(&state, &success).is_none());
        state.next_queued().unwrap();
        assert_eq!(
            completion(&state, &success).as_deref(),
            Some("/test project")
        );
    }

    #[test]
    fn skip_stopped_failed_and_unmanaged_turns() {
        let mut state = chat("codex-acp");
        for reason in ["cancelled", "refusal", "max_tokens", "max_turn_requests"] {
            assert!(completion(&state, &Ok(json!({"stopReason": reason}))).is_none());
        }
        assert!(completion(&state, &Err(AcpError::new(-1, "failed"))).is_none());
        state.stop_sent = Some(std::time::Instant::now());
        assert!(completion(&state, &Ok(json!({"stopReason": "end_turn"}))).is_none());
        assert!(project(&chat("other")).is_none());
        state.workspace.as_mut().unwrap().host = Some("remote".into());
        assert!(project(&state).is_none());
    }
}

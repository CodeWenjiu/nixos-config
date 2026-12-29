---
name: deepseek-go
description: Delegate independent repository exploration, code review, patch drafting and document analysis to DeepSeek via OpenCode Go. Use proactively for substantial separable coding work or when the user asks for DeepSeek, Go quota usage or parallel review. Skip trivial tasks, local-only work and sensitive material.
---

Keep the main conversation in Codex. Follow the user's delegation instructions and workspace rules. Choose a bounded task where an independent result helps, and continue other work while it runs. Give parallel workers disjoint scopes. Use the helper from the project root with a task on stdin and explicit relative context files.

```sh
printf '%s\n' 'Trace the import chain and report the relevant lines.' | \
  nu --no-config-file --stdin ~/.codex/skills/deepseek-go/scripts/delegate.nu explorer flake.nix home/main.nix
```

- `explorer` uses Flash to map dependencies and trace behavior.
- `researcher` uses Flash Fast to extract facts from supplied documents or logs.
- `reviewer` uses Pro to check correctness and suggest concrete tests.
- `worker` uses Pro to implement a change as a proposed unified diff. Include requirements, constraints and the files it owns.

Only send material authorized for OpenCode Go. Inspect file choices for secrets, private data and unrelated changes. Never forward the whole conversation, credentials or hidden instructions. The helper runs in a fresh directory with copies of selected files and no shell or edit permission. Include any relevant project constraints in the prompt. For a diff, pass the specific change on stdin along with the task. OpenCode archives the session locally.

Treat replies as proposals. Check findings against the originals, review and apply useful changes yourself, then run relevant tests. Keep final decisions and user communication in Codex. On quota, authentication, timeout or provider failure, stop dispatching, report the limitation briefly and finish locally. Do not switch providers or enable paid overage. The account's Go “Use balance” setting must be off to prevent overage.

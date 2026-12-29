{
  config,
  pkgs,
  ...
}:
let
  # The Web UI is published on the tailnet by nixos/services/tailscale.nix (a root
  # oneshot running `tailscale serve`); dsh itself only needs to know which
  # authority the remote browser will use, or every /api call is rejected by
  # the browser-trust fence.
  dshWebHost = "wenjiu.tail7b861.ts.net";
  dshWebPort = 8080;
in
{
  home.packages = with pkgs; [
    # cursor-cli
    codex
    codex-acp
    # claude-code
    opencode
    deepseek-harness
    antigravity-cli
    python3 # Common runtime for agent-generated scripts.
  ];

  # Long-running Web UI with the tailnet flags baked in. The launch URL carries
  # a one-shot token; read it with:
  #   journalctl --user -u dsh-web -n 40 --no-pager | grep -o 'http[^ ]*'
  systemd.user.services.dsh-web = {
    Unit = {
      Description = "DeepSeek Harness Web UI (tailnet)";
    };
    Service = {
      ExecStart = "${pkgs.deepseek-harness}/bin/dsh web --no-open --port 3080 --public-url http://${dshWebHost}:${toString dshWebPort}/ --trusted-host ${dshWebHost}";
      WorkingDirectory = config.home.homeDirectory;
      Restart = "on-failure";
      RestartSec = 15;
    };
    Install.WantedBy = [ "default.target" ];
  };

  home.sessionPath = [
    "${config.home.homeDirectory}/.cache/.bun/bin"
  ];
}

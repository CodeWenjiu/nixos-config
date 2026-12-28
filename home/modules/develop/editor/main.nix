{ ... }:
let
  terminals = "helix";
in
{
  imports = [
    ./terminals/${terminals}/main.nix
    ./deepseek-go.nix
    ./winc.nix
    ./zeditor.nix
    ./zed-thread-prune.nix
    # ./vscode.nix
    ./vibe.nix
  ];
}

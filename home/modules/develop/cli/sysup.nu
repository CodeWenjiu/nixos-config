# Try every input even when one upstream is unavailable.
def update-flake-inputs [inputs: list<string>] {
  mut failed: list<string> = []
  for input in $inputs {
    let ok = try {
      nix flake update $input
      $env.LAST_EXIT_CODE == 0
    } catch { false }
    if not $ok {
      $failed = ($failed | append $input)
    }
  }
  if ($failed | is-not-empty) {
    error make {msg: $"Failed to update: ($failed | str join ', ')"}
  }
  print $"Updated ($inputs | str join ', ')"
}

def sysup-core [] {
  update-flake-inputs [nixpkgs home-manager niri noctalia]
}

def sysup-extra [] {
  update-flake-inputs [
    nixpkgs-lazy minegrub-theme endfield-remote rscode vscode-server
    nix-craftapps rigili wowtype
  ]
}

def sysup-pkgs [package?: string] {
  if $package == null {
    nix run .#update-pkgs
  } else {
    nix run .#update-pkgs -- $package
  }
  if $env.LAST_EXIT_CODE != 0 { error make {msg: 'sysup-pkgs: update failed'} }
}

def --env sysup-all [] {
  nix flake update
  if $env.LAST_EXIT_CODE != 0 { error make {msg: 'sysup-all: flake update failed'} }
  sysup-pkgs
}

alias sysup = sysup-all

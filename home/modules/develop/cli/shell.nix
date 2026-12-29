{
  pkgs,
  config,
  lib,
  ...
}:
{
  home.sessionPath = [
    "${config.home.homeDirectory}/.apps"
  ];

  # Earlier config.nu wrote a second prompt into Nushell's autoload directory.
  # Retire it only if it still exactly matches Starship's generated script.
  home.activation.retireStarshipAutoload = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    legacy="${config.xdg.dataHome}/nushell/vendor/autoload/starship.nu"
    if [[ -f "$legacy" && ! -L "$legacy" ]] &&
      "${config.home.profileDirectory}/bin/starship" init nu | ${pkgs.diffutils}/bin/cmp -s - "$legacy"; then
      run ${pkgs.coreutils}/bin/mv -n -- "$legacy" "$legacy.before-nix"
    fi
  '';

  programs = {
    nushell = {
      enable = true;
      loadSessionVariables = true;

      plugins = [ pkgs.nushellPlugins.gstat ];
      settings = {
        show_banner = false;
        completions = {
          case_sensitive = false;
          quick = true;
          partial = true;
          algorithm = "fuzzy";
          external = {
            enable = true;
            max_results = 100;
          };
        };
      };

      extraConfig = ''
        # Winc otherwise sends Ctrl+Backspace as Ctrl+H (delete one character).
        if $env.TERM_PROGRAM? == "winc" {
          $env.config.use_kitty_protocol = true
        }

        def --env sysrebuild [name] {
          let cpu_count = (sys cpu | length);
          let is_laptop = ((ls /sys/class/power_supply/ | where name =~ "BAT" | length) > 0);
          let cores = if $is_laptop { ($cpu_count // 2) } else { $cpu_count };
          sudo nixos-rebuild switch --flake .#($name) --cores $cores --max-jobs 2;
        }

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
          update-flake-inputs [nixpkgs-lazy minegrub-theme vscode-server]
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
      '';
      shellAliases = {
        c = "clear";
        "cd.." = "cd ..";
        rg = "rg --no-heading --line-number";
        zed = "zeditor";
      };
    };
    carapace.enable = true;
    starship.enable = true;
    pay-respects = {
      enable = true;
      options = [ "--alias" "fuck" ];
    };
  };
}

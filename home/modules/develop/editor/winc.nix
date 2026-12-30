{ config, desktopFont, lib, pkgs, ... }:
let
  winc = pkgs.localApps.winc;
  focusShortcuts = {
    focusFiles = [ "alt+shift+h" ];
    focusTerminal = [ "alt+shift+j" ];
    focusEditor = [ "alt+shift+k" ];
    focusAgentInput = [ "alt+shift+l" ];
  };
  settings = pkgs.writeText "winc-settings.json" (
    builtins.toJSON (import ./winc-settings.nix {
      inherit desktopFont;
      focusShortcuts = lib.optionalAttrs winc.supportsFocusCommands focusShortcuts;
    })
  );
  # Winc rewrites its settings. Merge only managed keys, leaving
  # plugin preferences, credentials and other local settings out of the store.
  mergeSettings = pkgs.writeShellApplication {
    name = "winc-merge-settings";
    runtimeInputs = [ pkgs.coreutils pkgs.jq ];
    text = ''
      file="$1/config.json"
      if [[ -L "$file" || ( -e "$file" && ! -f "$file" ) ]]; then
        echo "Skipping non-regular Winc config: $file" >&2
        exit 0
      fi
      if [[ ! -e "$file" ]]; then
        install -Dm600 ${settings} "$file"
        exit 0
      fi
      tmp=$(mktemp "$file.XXXXXX")
      trap 'rm -f "$tmp"' EXIT
      jq -es --slurpfile managed ${settings} '
        if length == 1 and (.[0] | type) == "object" then .[0] * $managed[0]
        else error("Expected a single Winc configuration object") end
        ${lib.optionalString (!winc.supportsFocusCommands) ''
          # Retire only our old defaults when the package drops the focus patch.
          | reduce (${builtins.toJSON focusShortcuts} | to_entries[]) as $binding (.;
              if .keyboard.shortcuts[$binding.key] == $binding.value
              then del(.keyboard.shortcuts[$binding.key]) else . end)
        ''}
      ' "$file" > "$tmp"
      if ! jq -e --slurpfile merged "$tmp" '. == $merged[0]' "$file" >/dev/null; then
        if [[ ! -e "$file.before-nix" && ! -L "$file.before-nix" ]]; then
          install -m600 "$file" "$file.before-nix"
        fi
        mv -f "$tmp" "$file"
      fi
    '';
  };
  # Keep the lead-in in the same stream so idle Bluetooth sinks wake before the chime.
  sounds = pkgs.runCommandLocal "winc-notification-sounds" { } ''
    theme=${pkgs.sound-theme-freedesktop}/share/sounds/freedesktop/stereo
    mkdir -p "$out"
    ln -s "$theme/message.oga" "$out/message.oga"
    ${pkgs.ffmpeg-headless}/bin/ffmpeg -nostdin -loglevel error \
      -i "$theme/message-new-instant.oga" -af 'volume=4dB,adelay=300:all=1' \
      -c:a pcm_s24le "$out/end-turn.wav"
  '';
  playSound = name:
    "${pkgs.coreutils}/bin/timeout 5 ${pkgs.pipewire}/bin/pw-play --media-role Notification ${sounds}/${name}";
  permission = pkgs.writeShellScript "winc-permission" ''
    exec ${playSound "message.oga"}
  '';
  completion = pkgs.writeShellScript "winc-completion" ''
    ${playSound "end-turn.wav"} &
    # Waiting for a notification click must not hold the ACP stream open.
    export PATH=${lib.makeBinPath [ pkgs.libnotify config.programs.niri.package ]}
    exec ${pkgs.util-linux}/bin/setsid --fork ${pkgs.coreutils}/bin/timeout 90 \
      ${lib.getExe pkgs.nushell} --no-config-file ${./winc-notify.nu} "$1" ${lib.getExe winc}
  '';
  acpNotify = pkgs.writeShellScriptBin "acp-notify" ''
    exec ${pkgs.nushell}/bin/nu --no-config-file ${./winc-acp.nu} \
      "$PPID" ${permission} ${completion} "$@"
  '';
  codexAcp = pkgs.writeShellScriptBin "codex-acp" ''
    exec ${acpNotify}/bin/acp-notify ${pkgs.codex-acp}/bin/codex-acp "$@"
  '';
  # Only Winc's plugin should see the notifying adapter.
  wincAgent = pkgs.localApps.winc-agent.overrideAttrs (old: {
    nativeBuildInputs = old.nativeBuildInputs ++ [ pkgs.makeWrapper ];
    postFixup = ''
      wrapProgram "$out/share/winc/plugins/winc.agent/.winc-bin/winc-agent" \
        --prefix PATH : ${lib.makeBinPath [ codexAcp acpNotify ]}
    '';
  });
  plugin = "${wincAgent}/share/winc/plugins/winc.agent";
  pluginDir = "${config.xdg.configHome}/winc/plugins/winc.agent";
in
{
  home.packages = [
    winc
    pkgs.poppler-utils
  ];

  home.activation.wincSettings = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    run ${lib.getExe mergeSettings} "${config.xdg.configHome}/winc"
  '';

  # Winc skips symlinked plugin directories and manifests. Keep the directory
  # writable for icons, and leave manually installed copies alone.
  home.activation.wincAgent = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    if [ ! -L "${pluginDir}" ] && { [ ! -e "${pluginDir}" ] || [ -f "${pluginDir}/.nix-managed" ]; }; then
      # Mark a new install before copying so interrupted syncs can be retried.
      if [ ! -e "${pluginDir}" ]; then
        run mkdir -p "${pluginDir}"
        run touch "${pluginDir}/.nix-managed"
      fi
      run ${pkgs.rsync}/bin/rsync -rcp --chmod=u+w ${plugin}/ "${pluginDir}/"
    fi
  '';
}

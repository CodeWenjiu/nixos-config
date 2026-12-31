{ pkgs, lib, source }:
pkgs.rustPlatform.buildRustPackage {
  pname = "winc-agent";
  inherit (source) version src;

  # Only the plugin knows which messages are still queued in each chat.
  patches = [ ./winc-agent/notifications.patch ];
  nativeBuildInputs = [ pkgs.jq ];
  # Keep the upstream versions for just the Agent and its SDK. Regenerate
  # this lock with cargo metadata after narrowing the release workspace.
  cargoLock.lockFile = ./winc-agent/Cargo.lock;
  postPatch = ''
    sed -i '/^members = \[/,/^\]/c members = ["crates/winc-plugin", "plugins/agent"]' Cargo.toml
    cp ${./winc-agent/Cargo.lock} Cargo.lock
    cp ${./winc-agent/notifications.rs} plugins/agent/src/notifications.rs
  '';

  postInstall = ''
    dest="$out/share/winc/plugins/winc.agent"
    mkdir -p "$dest/.winc-bin"
    cp -r plugins/agent/{icons,locales,LICENSE,README*.md} "$dest/"
    # Keep Winc from replacing the patched executable with a release download.
    jq --arg version "$version" '.version = $version | del(.main.binaries)' \
      plugins/agent/plugin.json > "$dest/plugin.json"
    mv "$out/bin/winc-agent" "$dest/.winc-bin/"
  '';

  meta = {
    description = "Official ACP agent panel for Winc";
    homepage = "https://github.com/DEEIX-AI/winc-plugins/tree/main/plugins/agent";
    license = lib.licenses.mit;
    platforms = [ "x86_64-linux" ];
  };
}

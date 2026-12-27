{ pkgs, lib, source, pluginsSource }:
assert source.version == pluginsSource.version;
pkgs.stdenvNoCC.mkDerivation {
  pname = "winc-agent";
  inherit (source) version;
  src = pluginsSource.src;

  nativeBuildInputs = with pkgs; [ autoPatchelfHook jq unzip ];
  buildInputs = [ pkgs.stdenv.cc.cc.lib ];

  installPhase = ''
    runHook preInstall
    dest="$out/share/winc/plugins/winc.agent"
    mkdir -p "$dest/.winc-bin"
    cp -r plugins/agent/{icons,locales,LICENSE,README*.md} "$dest/"
    # Release tags still reference the previous binary download. Nix supplies
    # the matching executable locally, so Winc must not fetch it again.
    jq --arg version "$version" '.version = $version | del(.main.binaries)' \
      plugins/agent/plugin.json > "$dest/plugin.json"
    unzip -p ${source.src} winc-agent > "$dest/.winc-bin/winc-agent"
    chmod +x "$dest/.winc-bin/winc-agent"
    runHook postInstall
  '';

  meta = {
    description = "Official ACP agent panel for Winc";
    homepage = "https://github.com/DEEIX-AI/winc-plugins/tree/main/plugins/agent";
    license = lib.licenses.mit;
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
    platforms = [ "x86_64-linux" ];
  };
}

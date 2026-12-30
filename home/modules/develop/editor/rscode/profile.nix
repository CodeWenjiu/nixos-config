{ desktopFont, pkgs, rscode }:
let
  inherit (pkgs) lib;
  nu = lib.getExe pkgs.nushell;
  winc = import ../winc-settings.nix { inherit desktopFont; focusShortcuts = { }; };
  themeId = "wenjiu.noctalia-dark";
  themeVersion = "1.0.0";
  themeFile = "themes/noctalia-dark.json";
  themePath = "extensions/${themeId}-${themeVersion}/${themeFile}";
  manifest = pkgs.writeText "package.json" (builtins.toJSON {
    publisher = "wenjiu";
    name = "noctalia-dark";
    version = themeVersion;
    engines.vscode = "*";
    categories = [ "Themes" ];
    contributes.themes = [ {
      id = "Noctalia Dark";
      label = "Noctalia Dark";
      uiTheme = "vs-dark";
      path = "./${themeFile}";
    } ];
  });
  theme = pkgs.runCommandLocal "rscode-noctalia.vsix" { } ''
    mkdir -p extension/themes
    # The CLI writes its installation metadata into the extracted manifest.
    install -m644 ${manifest} extension/package.json
    echo '{"type":"dark","colors":{},"tokenColors":[]}' > extension/${themeFile}
    touch -t 198001010000 extension/package.json extension/${themeFile}
    ${pkgs.zip}/bin/zip -q -X "$out" extension/package.json extension/${themeFile}
  '';
  extensions = with pkgs.vscode-extensions; [
    ms-ceintl.vscode-language-pack-zh-hans
    jnoortheen.nix-ide
    thenuprojectcontributors.vscode-nushell-lang
    rust-lang.rust-analyzer
    myriad-dreamin.tinymist
    mshr-h.veriloghdl
    nefrob.vscode-just-syntax
    charliermarsh.ruff
  ];
  profile = pkgs.writeText "rscode-profile.json" (builtins.toJSON {
    inherit themePath;
    settings = import ./settings.nix { inherit pkgs winc; };
    keybindings = import ./keybindings.nix { inherit lib winc; };
    extensions = lib.listToAttrs (map (ext:
      lib.nameValuePair (lib.toLower ext.vscodeExtUniqueId) ext.src
    ) extensions) // {
      ${themeId} = theme;
      "nolanderc.glsl-analyzer" = pkgs.vscode-utils.fetchVsixFromVscodeMarketplace {
        publisher = "nolanderc";
        name = "glsl-analyzer";
        version = "1.3.0";
        hash = "sha256-M4Lx+8LlcD0UpREjUc9z1VOOxgIOmstbvuWYNEwnlWo=";
      };
    };
  });
in
{
  inherit themePath profile;
  template = pkgs.runCommandLocal "rscode-theme.json" { } ''
    ${nu} --no-config-file ${./theme.nu} ${../../../../desktop/noctalia/winc.json} > "$out"
  '';
  setup = pkgs.writeShellScript "rscode-setup" ''
    export PATH=${lib.makeBinPath [ pkgs.coreutils pkgs.gnugrep ]}:"$PATH"
    exec ${nu} --no-config-file ${./.}/setup.nu ${profile} ${lib.getExe rscode}
  '';
}

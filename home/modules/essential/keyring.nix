{ pkgs, ... }:
{
  # Let libsecret discover the Secret Service over D-Bus.
  services.gnome-keyring = {
    enable = true;
    components = [
      "secrets"
      "ssh"
    ];
  };

  home.packages = with pkgs; [
    libsecret
    seahorse
  ];
}

{
  imports = [ ./core/nix.nix ];

  i18n.defaultLocale = "zh_CN.UTF-8";
  networking.networkmanager.enable = true;

  security = {
    sudo.enable = false;
    sudo-rs.enable = true;
    polkit.enable = true;
    # Keep both sudo and TTY login password-based.
    pam.services.sudo.fprintAuth = false;
    pam.services.login.fprintAuth = false;
  };
}

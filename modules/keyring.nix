{ pkgs, ... }:
{
  # Enable gnome-keyring for credential storage
  services.gnome.gnome-keyring.enable = true;

  # Enable the keyring daemon in user sessions
  security.pam.services.login.enableGnomeKeyring = true;
  security.pam.services.passwd.enableGnomeKeyring = true;

  # Ensure keyring is unlocked on login
  security.pam.services.sddm.enableGnomeKeyring = true;
  security.pam.services.gdm.enableGnomeKeyring = true;

  # 包本身由 services.gnome.gnome-keyring 带进系统闭包，
  # services.dbus.packages 提供 D-Bus 服务文件，不用再往 systemPackages 里塞一份。

  # Enable D-Bus session services
  services.dbus.packages = with pkgs; [
    gnome-keyring
  ];

  # GNOME_KEYRING_CONTROL and SSH_AUTH_SOCK are automatically set
  # by PAM when gnome-keyring is enabled (see security.pam.services above).
  # No need to hardcode UID-based paths here.

  # The gnome-keyring service is automatically managed by the system
  # when services.gnome.gnome-keyring.enable = true is set
}

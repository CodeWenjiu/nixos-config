{
  services.gnome.gnome-keyring.enable = true;
  security.pam.services = {
    passwd.enableGnomeKeyring = true;
    sddm.enableGnomeKeyring = true;
  };
}

{
  users.users.jonty = {
    isNormalUser = true;
    extraGroups = [ "wheel" "networkmanager" ];
    # openssh.authorizedKeys.keys = [ "ssh-ed25519 ..." ];
  };
}

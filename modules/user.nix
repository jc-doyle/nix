# The one user (name set in flake.nix), plus home-manager. Hosts pick home modules via
# home-manager.users.${user}.imports.
{ inputs, pkgs, user, ... }:
{
  imports = [ inputs.home-manager.nixosModules.home-manager ];

  users.users.${user} = {
    isNormalUser = true;
    extraGroups = [ "wheel" "networkmanager" ];
    shell = pkgs.zsh;
  };

  # Login shell must be enabled system-wide. The user's .zshrc runs compinit itself.
  programs.zsh = {
    enable = true;
    enableGlobalCompInit = false;
  };

  home-manager = {
    useGlobalPkgs = true;
    useUserPackages = true;
    backupFileExtension = "hm-backup"; # move aside files that were there before
    users.${user}.imports = [ ./home ];
  };
}

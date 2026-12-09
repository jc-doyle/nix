{ inputs, pkgs, ... }:
{
  imports = [ inputs.home-manager.nixosModules.home-manager ];

  users.users.jonty = {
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
    backupFileExtension = "hm-backup"; # move aside files that were there before (e.g. niri's default config)
    users.jonty = ./home.nix;
  };
}

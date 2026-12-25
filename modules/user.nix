# The one user (name set in flake.nix), plus home-manager. Hosts pick home modules via
# home-manager.users.${user}.imports.
{
  inputs,
  pkgs,
  user,
  ...
}:
{
  imports = [ inputs.home-manager.nixosModules.home-manager ];

  users.users.${user} = {
    isNormalUser = true;
    extraGroups = [
      "wheel"
      "networkmanager"
    ];
    shell = pkgs.zsh;
  };

  # Login shell must be enabled system-wide. The user's .zshrc runs compinit itself.
  programs.zsh = {
    enable = true;
    enableGlobalCompInit = false;
    # zsh config in ~/.config/zsh, environment from home.sessionVariables / home.sessionPath
    shellInit = ''
      export ZDOTDIR="$HOME/.config/zsh"
      hm_vars="/etc/profiles/per-user/$USER/etc/profile.d/hm-session-vars.sh"
      [ -r "$hm_vars" ] && . "$hm_vars"
      unset hm_vars
    '';
  };

  home-manager = {
    useGlobalPkgs = true;
    useUserPackages = true;
    extraSpecialArgs = { inherit inputs; };
    backupFileExtension = "hm-backup"; # move aside files that were there before
    users.${user}.imports = [ ./home ];
  };
}

{ pkgs, ... }:
{
  nix.settings = {
    experimental-features = [ "nix-command" "flakes" ];
    auto-optimise-store = true;
    use-xdg-base-directories = true; # ~/.local/state/nix instead of ~/.nix-profile, ~/.nix-defexpr
  };
  nix.gc = {
    automatic = true;
    dates = "weekly";
    options = "--delete-older-than 14d";
  };

  time.timeZone = "Africa/Johannesburg";
  i18n.defaultLocale = "en_US.UTF-8";

  networking.networkmanager.enable = true;

  # Compressed swap in RAM, so memory pressure doesn't end in killed builds.
  zramSwap.enable = true;

  environment.systemPackages = with pkgs; [ git vim curl just ];
}

{ pkgs, ... }:
{
  # System-wide key remapping
  services.keyd = {
    enable = true;
    keyboards.default = {
      ids = [ "*" ];
      settings.main = {
        capslock = "esc";
        esc = "capslock";
      };
    };
  };

  nix.settings = {
    experimental-features = [
      "nix-command"
      "flakes"
    ];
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
  systemd.services.NetworkManager-wait-online.enable = false;

  zramSwap.enable = true;

  # runs prebuilt binaries (uv's pythons, npm packages)
  programs.nix-ld.enable = true;

  environment.systemPackages = with pkgs; [
    git
    vim
    curl
    just
  ];
}

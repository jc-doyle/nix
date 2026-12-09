{ inputs, pkgs, ... }:
{
  imports = [ inputs.noctalia.nixosModules.default ];

  programs.niri.enable = true;

  # Bar, launcher, notifications, lock screen, night light; started by niri (spawn-at-startup).
  # recommendedServices: NetworkManager, Bluetooth, UPower, power profiles.
  programs.noctalia = {
    enable = true;
    recommendedServices.enable = true;
  };

  # Login screen (nixpkgs module): sets up greetd, Polkit and AccountsService.
  # Lists the niri session registered by programs.niri.
  services.displayManager.noctalia-greeter = {
    enable = true;
    cursorTheme = {
      package = pkgs.bibata-cursors;
      name = "Bibata-Modern-Ice";
    };
  };

  # Plain PipeWire. On Apple Silicon the asahi module adds its DSP config on top.
  security.rtkit.enable = true;
  services.pipewire = {
    enable = true;
    alsa.enable = true;
    pulse.enable = true;
  };

  environment.systemPackages = with pkgs; [
    xwayland-satellite # niri starts it on demand for X11 apps
    bibata-cursors # used by niri and the greeter
  ];

  fonts = {
    enableDefaultPackages = true; # fallback coverage (symbols, other scripts)
    packages = [
      (pkgs.callPackage ../pkgs/iosevka-custom { })
      pkgs.nerd-fonts.symbols-only # icon glyphs as a fallback, no patched font needed
      pkgs.noto-fonts-color-emoji
    ];
    fontconfig.defaultFonts = {
      monospace = [ "Iosevka Custom" ];
      sansSerif = [ "Iosevka Custom" ];
      serif = [ "Iosevka Custom" ];
      emoji = [ "Noto Color Emoji" ];
    };
  };
}

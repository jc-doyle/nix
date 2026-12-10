{ pkgs, ... }:
{
  programs.niri.enable = true;

  # Services Noctalia's network, bluetooth, battery and power-profile widgets use.
  # (NetworkManager is in base.nix.)
  hardware.bluetooth.enable = true;
  services.upower.enable = true;
  services.power-profiles-daemon.enable = true;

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
    noctalia # bar, launcher, notifications, lock screen; started by niri (spawn-at-startup)
    xwayland-satellite # niri starts it on demand for X11 apps
    bibata-cursors # used by niri and the greeter
  ];

  nixpkgs.config.allowUnfreePredicate = pkg: pkgs.lib.getName pkg == "sf-pro-display";

  fonts = {
    enableDefaultPackages = true;
    packages = [
      (pkgs.callPackage ../pkgs/iosevka-custom { })
      (pkgs.callPackage ../pkgs/sf-pro-display { })
      pkgs.nerd-fonts.symbols-only # icons for SF Pro Display text
      pkgs.noto-fonts-color-emoji
    ];
    fontconfig.defaultFonts = {
      monospace = [ "Iosevka Custom" ];
      sansSerif = [ "SF Pro Display" ];
      serif = [ "SF Pro Display" ];
      emoji = [ "Noto Color Emoji" ];
    };
  };
}

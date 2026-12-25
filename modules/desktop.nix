{
  config,
  pkgs,
  user,
  ...
}:
let
  greeterUser = config.services.greetd.settings.default_session.user;
in
{
  # niri is the only session; noctalia starts from configs/niri/config.kdl.
  programs.niri.enable = true;

  # Trash and mounts for luciole and lf (luciole's wrapper adds gvfs' GIO modules).
  services.gvfs.enable = true;

  # Luciole's own colours come from Noctalia's built-in luciole template, which
  # writes ~/.config/luciole/colors.toml. GTK stays the fallback for the other
  # interfaces (screenshots, settings) and for its file picker.
  xdg.portal = {
    enable = true;
    extraPortals = [
      pkgs.luciole
      pkgs.xdg-desktop-portal-gtk
    ];
    config.common = {
      default = [ "gtk" ];
      "org.freedesktop.impl.portal.FileChooser" = [
        "luciole"
        "gtk"
      ];
    };
  };

  # Services Noctalia's network, bluetooth, battery and power-profile widgets use.
  # (NetworkManager is in base.nix.)
  hardware.bluetooth.enable = true;
  services.upower.enable = true;
  services.power-profiles-daemon.enable = true;

  # Declarative login screen: the Nord palette, font, radius and password style
  # from configs/noctalia/config.toml. This is greeter.toml, so Noctalia Sync
  # cannot change it.
  services.displayManager.noctalia-greeter = {
    enable = true;
    cursorTheme = {
      package = pkgs.bibata-cursors;
      name = "Bibata-Modern-Ice";
    };
    settings = {
      appearance = {
        scheme = "Synced";
        theme_mode = "dark";
        password_style = "random";
        corner_radius_scale = 0.35;
        font_family = "SF Pro Display";
        palette = {
          primary = "#8fbcbb";
          on_primary = "#2e3440";
          secondary = "#88c0d0";
          on_secondary = "#2e3440";
          tertiary = "#5e81ac";
          on_tertiary = "#2e3440";
          error = "#bf616a";
          on_error = "#2e3440";
          surface = "#2e3440";
          on_surface = "#eceff4";
          surface_variant = "#3b4252";
          on_surface_variant = "#d8dee9";
          outline = "#505a70";
          shadow = "#2e3440";
          hover = "#5e81ac";
          on_hover = "#2e3440";
        };
        wallpaper = {
          path = "/var/lib/noctalia-wallpaper/current";
          fill_mode = "crop";
          fill_color = "#2e3440";
        };
      };
    };
  };

  # Noctalia's wallpaper hook writes the applied image here; the greeter reads it.
  systemd.tmpfiles.settings."10-noctalia-wallpaper" = {
    "/var/lib/noctalia-wallpaper".d = {
      user = user;
      group = greeterUser;
      mode = "0750";
    };
  };

  environment.etc."noctalia/wallpaper-hook" = {
    mode = "0755";
    source = pkgs.writeShellScript "noctalia-wallpaper-hook" ''
      dst=/var/lib/noctalia-wallpaper/current
      src=''${NOCTALIA_WALLPAPER_PATH:-}
      if [ ! -f "''${src:-/nonexistent}" ]; then
        src=$(${pkgs.noctalia}/bin/noctalia msg config-get wallpaper.last.path 2>/dev/null || true)
      fi
      src=''${src#\"}
      src=''${src%\"}
      if [ ! -f "''${src:-/nonexistent}" ]; then
        src=$(${pkgs.findutils}/bin/find "$HOME/pictures/wallpapers" -maxdepth 1 -type f -print -quit 2>/dev/null)
      fi
      [ -f "$src" ] || exit 0
      ${pkgs.coreutils}/bin/install -Dm0644 "$src" "$dst"
    '';
  };

  # Chromium's default download directory follows this policy; Firefox is set in browser.nix.
  environment.etc."chromium/policies/managed/downloads.json".text = builtins.toJSON {
    DownloadDirectory = "${config.users.users.${user}.home}/downloads";
  };

  # Plain PipeWire. On Apple Silicon the asahi module adds its DSP config on top.
  security.rtkit.enable = true;
  services.pipewire = {
    enable = true;
    alsa.enable = true;
    pulse.enable = true;
  };

  environment.systemPackages = with pkgs; [
    noctalia # bar, launcher, notifications, lock screen; started by niri (autostart)
    xwayland-satellite # X11 apps under niri
    bibata-cursors
  ];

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

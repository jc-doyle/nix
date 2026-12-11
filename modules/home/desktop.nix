# User side of modules/desktop.nix: compositor and noctalia configs, tools the keybinds call.
{ pkgs, link, ... }:
{
  home.packages = with pkgs; [
    playerctl
    brightnessctl
    wl-clipboard
  ];

  # linked file by file so a host can replace just host.kdl / host.toml
  xdg.configFile = {
    "niri/config.kdl".source = link "niri/config.kdl";
    "niri/keybinds.kdl".source = link "niri/keybinds.kdl";
    "niri/host.kdl".source = link "niri/host.kdl";
    "umbriel/config.toml".source = link "umbriel/config.toml";
    "umbriel/keybinds.toml".source = link "umbriel/keybinds.toml";
    "umbriel/host.toml".source = link "umbriel/host.toml";
    "noctalia/config.toml".source = link "noctalia/config.toml";
  };
}

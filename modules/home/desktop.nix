# User side of modules/desktop.nix: niri and noctalia configs, tools the keybinds call.
{ pkgs, link, ... }:
{
  home.packages = with pkgs; [
    playerctl
    brightnessctl
    wl-clipboard
    jq # pi-nvim-env
  ];

  # Live link so script edits apply without a rebuild.
  home.file.".local/bin/pi-nvim-env".source = link "bin/pi-nvim-env";

  # linked file by file so a host can replace just host.kdl
  xdg.configFile = {
    "niri/config.kdl".source = link "niri/config.kdl";
    "niri/keybinds.kdl".source = link "niri/keybinds.kdl";
    "niri/host.kdl".source = link "niri/host.kdl";
    "noctalia/config.toml".source = link "noctalia/config.toml";
  };
}

{ config, pkgs, osConfig, ... }:
let
  # Live links into the repo checkout: edits apply immediately, no rebuild.
  dotfiles = "${config.home.homeDirectory}/nix/users/jonty/dotfiles";
  link = name: config.lib.file.mkOutOfStoreSymlink "${dotfiles}/${name}";

  # Pure without its initial blank line (same patch the old install.zsh applied).
  pure = pkgs.pure-prompt.overrideAttrs {
    postPatch = "sed -i '/spacious/{n;s/print//}' pure.zsh";
  };
in
{
  # Set once per machine at first activation, like the system's. Never change it afterwards.
  home.stateVersion = osConfig.system.stateVersion;

  home.packages = with pkgs; [
    kitty
    playerctl
    brightnessctl
    fzf
  ];

  xdg.configFile = {
    "niri".source = link "niri";
    "kitty".source = link "kitty";
    "noctalia/config.toml".source = link "noctalia/config.toml";
    "zsh".source = link "zsh";
  };

  # zsh reads ~/.zshenv first: point it at ~/.config/zsh and load the environment.
  home.file.".zshenv".text = ''
    export ZDOTDIR="$HOME/.config/zsh"
    source "$ZDOTDIR/env.zsh"
  '';

  # Plugins from nixpkgs, sourced by settings.zsh from ~/.local/share/zsh/plugins.
  xdg.dataFile = {
    "zsh/plugins/pure".source = "${pure}/share/zsh/site-functions";
    "zsh/plugins/zsh-vi-mode".source = "${pkgs.zsh-vi-mode}/share/zsh-vi-mode";
    "zsh/plugins/zsh-autosuggestions".source = "${pkgs.zsh-autosuggestions}/share/zsh-autosuggestions";
    "zsh/plugins/zsh-syntax-highlighting".source = "${pkgs.zsh-syntax-highlighting}/share/zsh-syntax-highlighting";
    "zsh/plugins/zsh-history-substring-search".source =
      "${pkgs.zsh-history-substring-search}/share/zsh-history-substring-search";
  };
}

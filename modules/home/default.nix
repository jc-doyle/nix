# Base for every home: stateVersion and the `link` helper the other home modules use.
{ config, osConfig, ... }:
let
  host = osConfig.networking.hostName;
  repo = "${config.home.homeDirectory}/nix";
in
{
  # Set once per machine at first activation, like the system's. Never change it afterwards.
  home.stateVersion = osConfig.system.stateVersion;

  xdg.enable = true;
  home.preferXdgDirectories = true;

  # link "nvim": live link into the repo checkout (edits apply immediately, no rebuild).
  # hosts/<host>/dotfiles/<name> replaces dotfiles/<name> on that host.
  _module.args.link =
    name:
    config.lib.file.mkOutOfStoreSymlink (
      if builtins.pathExists ../../hosts/${host}/dotfiles/${name} then
        "${repo}/hosts/${host}/dotfiles/${name}"
      else
        "${repo}/dotfiles/${name}"
    );
}

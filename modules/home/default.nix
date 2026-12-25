# Base for every home: stateVersion and the `link` helper the other home modules use.
{
  config,
  lib,
  osConfig,
  pkgs,
  ...
}:
let
  host = osConfig.networking.hostName;
  repo = "${config.home.homeDirectory}/nix";
in
{
  # Set once per machine at first activation, like the system's. Never change it afterwards.
  home.stateVersion = osConfig.system.stateVersion;

  xdg.enable = true;
  home.preferXdgDirectories = true;

  xdg.userDirs = {
    enable = true;
    download = "${config.home.homeDirectory}/downloads";
    pictures = "${config.home.homeDirectory}/pictures";
    # Only downloads and pictures are wanted; don't point apps at ~/Documents,
    # ~/Desktop, etc. (some create them on demand).
    desktop = null;
    documents = null;
    music = null;
    projects = null;
    publicShare = null;
    templates = null;
    videos = null;
  };

  home.activation.mediaDirs = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    run mkdir -p ${config.home.homeDirectory}/downloads ${config.home.homeDirectory}/pictures/wallpapers ${config.home.homeDirectory}/pictures/screenshots
  '';

  # GTK apps (Firefox dialogs) follow the Nord palette; luciole is not GTK and
  # gets its palette from Noctalia's luciole template instead.
  gtk = {
    enable = true;
    colorScheme = "dark";
    theme = {
      name = "Nordic";
      package = pkgs.nordic;
    };
    iconTheme = {
      name = "Papirus";
      package = pkgs.papirus-nord;
    };
    font = {
      name = "SF Pro Display";
      size = 11;
    };
  };

  # link "nvim": live link into the repo checkout (edits apply immediately, no rebuild).
  # hosts/<host>/configs/<name> replaces configs/<name> on that host.
  _module.args.link =
    name:
    config.lib.file.mkOutOfStoreSymlink (
      if builtins.pathExists ../../hosts/${host}/configs/${name} then
        "${repo}/hosts/${host}/configs/${name}"
      else
        "${repo}/configs/${name}"
    );
}

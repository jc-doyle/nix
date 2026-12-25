# File managers (lf, luciole) and the tools their previews and commands call.
{ pkgs, link, ... }:
{
  home.packages = with pkgs; [
    lf
    luciole # native Wayland, the GUI file manager behind Mod+e
    bat
    chafa
    poppler-utils # pdftotext
    unzip
    zip
    p7zip
    gtrash
    xdg-utils
  ];

  # Luciole reads config.toml as the base and saves Settings changes to
  # settings.toml. Both are linked into the repo: luciole writes through the
  # symlink, so GUI edits land in the checkout and hosts share them.
  xdg.configFile = {
    "lf".source = link "lf";
    "luciole/config.toml".source = link "luciole/config.toml";
    "luciole/settings.toml".source = link "luciole/settings.toml";
  };

  # Luciole (GIO) and gtrash both use the freedesktop Trash: $XDG_DATA_HOME/Trash
  # for home files, $topdir/.Trash-$uid on other mounts. That is why lf and
  # luciole list the same items; never point GTRASH_HOME_TRASH_DIR elsewhere.
  # Prune only the home trash, so it cannot grow without bound.
  systemd.user.services.gtrash-prune = {
    Unit.Description = "Prune the home trash";
    Service = {
      Type = "oneshot";
      ExecStart = "${pkgs.gtrash}/bin/gtrash prune --trash-dir %h/.local/share/Trash --day 30 --size 5GB --force";
    };
  };

  systemd.user.timers.gtrash-prune = {
    Unit.Description = "Daily prune of the home trash";
    Timer = {
      OnCalendar = "daily";
      Persistent = true;
    };
    Install.WantedBy = [ "timers.target" ];
  };
}

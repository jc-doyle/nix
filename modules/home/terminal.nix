{ pkgs, link, ... }:
{
  home.packages = [ pkgs.kitty ];
  xdg.configFile."kitty".source = link "kitty";
}

{ pkgs, link, ... }:
{
  home.packages = [ pkgs.kitty ];
  home.sessionVariables.TERMINAL = "kitty";
  xdg.configFile."kitty".source = link "kitty";
}

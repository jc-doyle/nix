{ pkgs, link, ... }:
{
  home.packages = [ pkgs.kitty ];
  home.sessionVariables.TERMINAL = "kitty";

  # linked file by file so a host can replace just font-size.conf
  xdg.configFile = {
    "kitty/colors.conf".source = link "kitty/colors.conf";
    "kitty/font-size.conf".source = link "kitty/font-size.conf";
    "kitty/kitty.conf".source = link "kitty/kitty.conf";
  };
}

# lf and the tools its previews and commands call.
{ pkgs, ... }:
{
  home.packages = with pkgs; [
    firefox-bin
  ];
}


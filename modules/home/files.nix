# lf and the tools its previews and commands call.
{ pkgs, link, ... }:
{
  home.packages = with pkgs; [
    lf
    bat
    chafa
    poppler-utils # pdftotext
    unzip
    zip
    p7zip
    gtrash
    xdg-utils
  ];

  xdg.configFile."lf".source = link "lf";
}

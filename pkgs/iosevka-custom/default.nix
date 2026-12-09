# Prebuilt Iosevka Custom (family "Iosevka Custom"), from the dotfiles' build.toml. OFL licensed.
{ runCommand }:
runCommand "iosevka-custom" { } ''
  install -Dm444 -t $out/share/fonts/truetype ${./ttf}/*.ttf
''

# Apple re-releases at the same URL; update the hash when the download changes.
{
  fetchurl,
  runCommand,
  _7zz,
  cpio,
}:
let
  src = fetchurl {
    url = "https://devimages-cdn.apple.com/design/resources/download/SF-Pro.dmg";
    hash = "sha256-CtitFyghLPSBIGyYseX4r+bo2XPhTRw30SXW5Uma1u0=";
  };
in
runCommand "sf-pro-display"
  {
    nativeBuildInputs = [
      _7zz
      cpio
    ];
  }
  ''
    7zz x ${src} SFProFonts.pkg
    7zz x SFProFonts.pkg SFProFontsPackage.pkg/Payload
    gzip -dc SFProFontsPackage.pkg/Payload | cpio -idm --quiet '*/SF-Pro-Display-*'
    install -Dm444 -t $out/share/fonts/opentype Library/Fonts/SF-Pro-Display-*.otf
  ''

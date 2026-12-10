{
  lib,
  fetchurl,
  runCommand,
  unzip,
}:
let
  src = fetchurl {
    url = "https://raw.githubusercontent.com/hesprs/hesprs/7664712f6e0c9ab33247a427969d9d4d3efe50e9/nixos/packages/sf-pro-display/sf-display.zip";
    hash = "sha256-Vp8j4/i82rcJgkr1trbfpKSqmGTktANLcJcLSO428vI=";
  };
in
runCommand "sf-pro-display"
  {
    nativeBuildInputs = [ unzip ];
    meta.license = lib.licenses.unfree;
  }
  ''
    unzip -j ${src} '*.OTF' -d $out/share/fonts/opentype
  ''

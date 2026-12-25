# build-plan.toml comes from typeof.net/Iosevka/customizer
{
  iosevka,
  nerd-font-patcher,
  runCommand,
}:
let
  plain =
    (iosevka.override {
      set = "Custom";
      privateBuildPlan =
        (builtins.fromTOML (builtins.readFile ./build-plan.toml)).buildPlans.iosevka-custom;
    }).overrideAttrs
      {
        # nixpkgs runs one job per core; each needs several GB, which OOMs on 8-16GB machines
        buildPhase = ''
          export HOME=$TMPDIR
          runHook preBuild
          npm run build --no-update-notifier --targets ttf::"$pname" -- --jCmd=2 | cat
          runHook postBuild
        '';
      };
in
# --mono: icons one cell wide; --makegroups -1: keep the "Iosevka Custom" family name
runCommand "iosevka-custom" { nativeBuildInputs = [ nerd-font-patcher ]; } ''
  mkdir -p $out/share/fonts/truetype
  for f in ${plain}/share/fonts/truetype/*.ttf; do
    nerd-font-patcher --mono --mdi --makegroups -1 --outputdir $out/share/fonts/truetype "$f"
  done
''

# build-plan.toml comes from typeof.net/Iosevka/customizer
{ iosevka }:
(iosevka.override {
  set = "Custom";
  privateBuildPlan = (builtins.fromTOML (builtins.readFile ./build-plan.toml)).buildPlans.iosevka-custom;
}).overrideAttrs
  {
    # nixpkgs runs one job per core; each needs several GB, which OOMs on 8-16GB machines
    buildPhase = ''
      export HOME=$TMPDIR
      runHook preBuild
      npm run build --no-update-notifier --targets ttf::"$pname" -- --jCmd=2 | cat
      runHook postBuild
    '';
  }

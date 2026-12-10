# Iosevka Custom (family "Iosevka Custom"), built from source with nixpkgs' Iosevka package.
# build-plan.toml is the plan from the customizer (typeof.net/Iosevka/customizer); edit it there.
# Not in the binary cache: builds locally, and rebuilds only when nixpkgs bumps Iosevka.
{ iosevka }:
iosevka.override {
  set = "Custom";
  privateBuildPlan = (builtins.fromTOML (builtins.readFile ./build-plan.toml)).buildPlans.iosevka-custom;
}

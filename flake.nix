{
  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    apple-silicon = {
      url = "github:nix-community/nixos-apple-silicon";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    agent-sandbox = {
      url = "github:archie-judd/agent-sandbox.nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    { nixpkgs, ... }@inputs:
    let
      user = "jonty"; # the one user on every host (scripts read it from the built config)
      mkHost =
        host:
        nixpkgs.lib.nixosSystem {
          # Platform comes from nixpkgs.hostPlatform in the host's hardware.nix.
          specialArgs = { inherit inputs user; };
          modules = [ ./hosts/${host} ];
        };
    in
    {
      nixosConfigurations.macbook = mkHost "macbook";

      # Default to every .nix file; bare `nix fmt` would read stdin.
      formatter = nixpkgs.lib.genAttrs [ "aarch64-linux" "x86_64-linux" ] (
        system:
        let
          pkgs = nixpkgs.legacyPackages.${system};
        in
        pkgs.writeShellApplication {
          name = "nixfmt";
          runtimeInputs = [
            pkgs.nixfmt
            pkgs.gitMinimal
          ];
          text = ''
            files=()
            expect_value=0
            for arg in "$@"; do
              if (( expect_value )); then
                expect_value=0
                continue
              fi
              case "$arg" in
                -w|--width|--indent|-f|--filename) expect_value=1 ;;
                -*) ;;
                *) files+=("$arg") ;;
              esac
            done

            if (( ''${#files[@]} == 0 )); then
              cd "$(git rev-parse --show-toplevel)"
              mapfile -d "" -t files < <(
                git ls-files -z --cached --others --exclude-standard -- '*.nix' |
                  while IFS= read -r -d "" file; do
                    [[ -f "$file" ]] && printf '%s\0' "$file"
                  done
              )
            fi
            exec nixfmt "$@" "''${files[@]}"
          '';
        }
      );
    };
}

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
    };
}

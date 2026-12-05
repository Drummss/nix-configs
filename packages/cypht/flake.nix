{
  description = "Cypht webmail packaged for NixOS";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

  outputs =
    { self, nixpkgs }:
    let
      system = "x86_64-linux";
      pkgs = import nixpkgs { inherit system; };
    in
    {
      packages.${system}.default =
        pkgs.callPackage ./package.nix { };

      # When consumed by another NixOS flake, build Cypht using that
      # consumer's nixpkgs package set.
      overlays.default = final: prev: {
        cypht = final.callPackage ./package.nix { };
      };

      nixosModules = {
        cypht = import ./module.nix;

        overlay = {
          nixpkgs.overlays = [
            self.overlays.default
          ];
        };

        default = {
          imports = [
            self.nixosModules.overlay
            self.nixosModules.cypht
          ];
        };
      };
    };
}
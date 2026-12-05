# Build with: nixos-rebuild --flake .#singularity build
#
# This file only wires inputs together. What runs on a host is decided in
# hosts/<name>/configuration.nix.
{
  description = "Drummss Big Bad Nix Configs";

  inputs = {
    nixpkgs = {
      url = "github:NixOS/nixpkgs/nixos-unstable-small";
    };
    nixpkgs-postgres = {
      url = "github:NixOS/nixpkgs/nixos-26.05";
    };
    authentik-nix = {
      url = "github:nix-community/authentik-nix";
    };
    infernal-ui = {
      url = "github:Drummss/infernal-ui/main";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    simple-nixos-mailserver = {
      url = "git+https://gitlab.com/simple-nixos-mailserver/nixos-mailserver.git?ref=main";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  # Wiki page on the output schema: https://nixos.wiki/wiki/Flakes#Output_schema
  outputs =
    {
      self,
      nixpkgs,
      nixpkgs-postgres,
      authentik-nix,
      infernal-ui,
      simple-nixos-mailserver,
    }:
    {
      # Our own packages, also usable from other flakes.
      overlays.default = import ./overlay.nix;

      # nixosConfigurations is the key that nixos-rebuild looks for.
      nixosConfigurations = {
        singularity = nixpkgs.lib.nixosSystem {
          system = "x86_64-linux";

          specialArgs = {
            postgresPkgs = nixpkgs-postgres.legacyPackages.x86_64-linux;
          };

          modules = [
            ./hosts/singularity/configuration.nix

            # Modules from other flakes.
            authentik-nix.nixosModules.default
            simple-nixos-mailserver.nixosModules.mailserver

            {
              # Make our packages and infernal-ui's available as pkgs.<name>.
              nixpkgs.overlays = [
                self.overlays.default
                infernal-ui.overlays.default
              ];

              # Work around broken NixOS documentation redirects.
              # TODO: Remove when fixed upstream.
              documentation.nixos.checkRedirects = false;

              # Pin the nixpkgs flake to match this flake's revision
              # Source: https://www.tweag.io/blog/2020-07-31-nixos-flakes/ "Pinning Nixpkgs"
              nix.registry.nixpkgs.flake = nixpkgs;
            }
          ];
        };
      };
    };
}

# This can be built with nixos-rebuild --flake .#myhost build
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
    pelican-wings = {
      url = "path:./packages/pelican-wings";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    infernal-ui = {
      url = "github:Drummss/infernal-ui/main";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    simple-nixos-mailserver = {
      url = "git+https://gitlab.com/simple-nixos-mailserver/nixos-mailserver.git?ref=main";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    cypht = {
      url = "path:./packages/cypht";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  # Outputs can be anything, but the wiki + some commands define their own
  # specific keys. Wiki page: https://nixos.wiki/wiki/Flakes#Output_schema
  outputs =
    {
      self,
      nixpkgs,
      nixpkgs-postgres,
      authentik-nix,
      pelican-wings,
      infernal-ui,
      simple-nixos-mailserver,
      cypht,
    }:
    {
      # nixosConfigurations is the key that nixos-rebuild looks for.
      nixosConfigurations = {
        singularity = nixpkgs.lib.nixosSystem {
          # A lot of times online you will see the use of flake-utils + a
          # function which iterates over many possible systems. My system
          # is x86_64-linux, so I'm only going to define that
          system = "x86_64-linux";

          specialArgs = {
            postgresPkgs = nixpkgs-postgres.legacyPackages.x86_64-linux;
          };

          # Import our old system configuration.nix
          modules = [
            ./hosts/singularity/configuration.nix

            ./modules/infernal-ui-docs.nix

            authentik-nix.nixosModules.default
            pelican-wings.nixosModules.default
            simple-nixos-mailserver.nixosModules.mailserver
            cypht.nixosModules.default

            {
              # Use our custom Pelican Wings implementation.
              disabledModules = [
                "services/misc/pelican-wings.nix"
              ];

              # Work around broken NixOS documentation redirects.
              # TODO: Remove when fixed upstream.
              documentation.nixos.checkRedirects = false;

              nixpkgs.overlays = [
                infernal-ui.overlays.default
              ];

              # Pin the nixpkgs flake to match this flake's revision
              # Source: https://www.tweag.io/blog/2020-07-31-nixos-flakes/ "Pinning Nixpkgs"
              nix.registry.nixpkgs.flake = nixpkgs;
            }
          ];
        };
      };
    };
}

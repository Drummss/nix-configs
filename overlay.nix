# Adds this repo's own packages to `pkgs`.
#
# An overlay is a function that takes the package set before (`prev`) and
# after (`final`) all overlays are applied, and returns attributes to add or
# replace. Once applied (see flake.nix), `pkgs.cypht` etc. work anywhere, the
# same as packages from nixpkgs.
final: prev: {
  codex-cli = final.callPackage ./packages/codex-cli { };
  cypht = final.callPackage ./packages/cypht { };
  # Replaces the pelican-wings package that ships with nixpkgs.
  pelican-wings = final.callPackage ./packages/pelican-wings { };
  pterodactyl-wings = final.callPackage ./packages/pterodactyl-wings { };
}

{
  lib,
  php84,
  fetchFromGitHub,
}:

let
  # Keep the PHP version explicit. This prevents a future nixpkgs change of
  # pkgs.php to PHP 8.5/8.6 from silently changing Cypht's runtime.
  #
  # Start with nixpkgs' normal PHP extensions and make sure Cypht's important
  # dependencies are present.
  cyphtPhp = php84.withExtensions (
    { enabled, all }:
    lib.unique (
      enabled
      ++ (with all; [
        curl
        dom
        fileinfo
        iconv
        mbstring
        openssl
        session
        soap
        sodium
      ])
    )
  );
in

cyphtPhp.buildComposerProject2 (finalAttrs: {
  pname = "cypht";
  version = "2.13.0";

  src = fetchFromGitHub {
    owner = "cypht-org";
    repo = "cypht";
    rev = "v${finalAttrs.version}";

    # hash = lib.fakeHash;
    hash = "sha256-PUp5phJjOdubr1TD6walM7OxsMSWNxgHvIyT43JTHO8=";
  };

  vendorHash = "sha256-oCQwZm8YcO5iZmLmoJE/4NkK1vt5Xz/HP2LXhfzkwiw=";

  # Cypht's composer.json produces validation warnings.
  # They do not prevent Composer from installing the locked dependencies.
  composerStrictValidation = false;

  php = cyphtPhp;

  passthru = {
    # module.nix uses the exact same PHP build to run PHP-FPM and
    # config_gen.php.
    phpPackage = cyphtPhp;

    # buildComposerProject2 installs PHP projects under share/php/<pname>.
    appSubdir = "share/php/cypht";
  };

  meta = {
    description = "Lightweight open-source webmail client";
    homepage = "https://cypht.org/";
    license = lib.licenses.lgpl21Only;
    platforms = lib.platforms.linux;
  };
})
{ config, pkgs, lib, ... }:

let
  domain = "docs.${config.unknin.domain}";
  secretsDir = "/var/secrets/bookstack";

  # Authentik group whose members become BookStack admins. BookStack matches
  # the "groups" claim against each role's "External Authentication IDs" field.
  adminGroup = "docs-admin";

  mysql = "${config.services.mysql.package}/bin/mysql";

  # unkn.in theme (./theme), built into the Nix store. @cssVersion@ and
  # @logoVersion@ become short hashes of those files, so changing either one
  # also changes its URL and browsers can't keep showing a cached old copy.
  themeName = "unknin";
  theme = pkgs.runCommand "bookstack-theme-${themeName}" { } ''
    cp -r ${./theme} $out
    chmod -R u+w $out
    substituteInPlace $out/layouts/parts/custom-styles.blade.php \
      --replace-fail "@cssVersion@" "${builtins.substring 0 10 (builtins.hashFile "sha256" ./theme/public/unknin.css)}"
    substituteInPlace $out/layouts/parts/header-logo.blade.php \
      --replace-fail "@logoVersion@" "${builtins.substring 0 10 (builtins.hashFile "sha256" ./theme/public/unknin-logo.svg)}"
  '';
in
{
  services.bookstack = {
    enable = true;
    hostname = domain;
    maxUploadSize = "100M";

    nginx = {
      forceSSL = true;
      useACMEHost = config.unknin.domain;
      # Public to anyone with a link, but kept out of search results.
      # `always` also tags error/redirect responses.
      extraConfig = ''
        add_header X-Robots-Tag "noindex, nofollow" always;
      '';

      # Unkn.In favicon (same image as Authentik's) at the paths BookStack links
      # to when no icon is uploaded in Settings → Customization. Browsers scale it.
      locations = lib.genAttrs
        (map (p: "= /${p}") [ "icon.png" "icon-180.png" "icon-128.png" "icon-64.png" "icon-32.png" "icon.ico" "favicon.ico" ])
        (_: {
          alias = "${theme}/public/unknin-favicon.png";
          extraConfig = ''
            types { } default_type image/png;   # force PNG, even for the .ico paths
            add_header X-Robots-Tag "noindex, nofollow" always;
          '';
        })
      // {
        # Theme CSS/logo straight from the store. Without this, the module's
        # `~ \.(js|css|…)$` rule looks for them in BookStack's own public/ and
        # 404s, and BookStack itself serves the SVG without an image type.
        # `^~` makes this prefix win over those regex locations.
        "^~ /theme/${themeName}/" = {
          alias = "${theme}/public/";
          extraConfig = ''
            expires 1d;
            add_header X-Robots-Tag "noindex, nofollow" always;
          '';
        };
      };
    };

    # Every key becomes a BookStack .env variable. A key ending in _FILE is
    # read from that file at start-up (with the suffix dropped), which keeps
    # secrets out of the world-readable Nix store.
    settings = {
      APP_KEY_FILE = "${secretsDir}/app-key";

      # Look for template overrides and /theme/<name>/ files in themes/unknin.
      APP_THEME = themeName;
      # Dark by default, like unkn.in. Applies to guests and to anyone who
      # hasn't picked a mode; the toggle in the user menu still works.
      APP_DEFAULT_DARK_MODE = true;

      # Let crawlers fetch pages so they actually see the noindex header above.
      # Blocking them in robots.txt would hide that header, and Google can still
      # list a blocked URL (title-only) if someone links to it.
      ALLOW_ROBOTS = true;

      # Unix-socket login: MariaDB checks the connecting Linux user, so no
      # database password is needed (same approach as the upstream NixOS test).
      DB_SOCKET = "/run/mysqld/mysqld.sock";
      DB_DATABASE = "bookstack";
      DB_USERNAME = "bookstack";

      # ---- Authentik (OIDC) ----
      AUTH_METHOD = "oidc";
      AUTH_AUTO_INITIATE = false;
      OIDC_NAME = "Authentik";
      OIDC_DISPLAY_NAME_CLAIMS = "name";
      OIDC_CLIENT_ID = "n1CwzaQMx2WoSYsxqkbTEJ055ipxpIzNUiP2wN7P";
      OIDC_CLIENT_SECRET_FILE = "${secretsDir}/oidc-client-secret";
      OIDC_ISSUER = "https://auth.${config.unknin.domain}/application/o/bookstack/";
      OIDC_ISSUER_DISCOVER = true;
      OIDC_END_SESSION_ENDPOINT = true;   # logging out of BookStack also ends the Authentik session

      # Authentik is the source of truth for roles: adding/removing a user from
      # a mapped group changes their BookStack role on their next login.
      OIDC_USER_TO_GROUPS = true;
      OIDC_GROUPS_CLAIM = "groups";
      OIDC_REMOVE_FROM_GROUPS = true;
    };
  };

  services.mysql = {
    ensureDatabases = [ "bookstack" ];
    ensureUsers = [
      {
        name = "bookstack";
        ensurePermissions."bookstack.*" = "ALL PRIVILEGES";
      }
    ];
  };

  systemd.tmpfiles.rules = [
    "d ${secretsDir} 0700 ${config.services.bookstack.user} root -"
    # BookStack's themes/ folder points at /var/lib/bookstack/themes; link our
    # store-built theme in there (L+ replaces the link on each rebuild).
    "L+ ${config.services.bookstack.dataDir}/themes/${themeName} - - - - ${theme}"
  ];

  # Re-run the template cache build (and restart PHP) when the theme changes.
  systemd.services.bookstack-setup.restartTriggers = [ theme ];
  systemd.services.phpfpm-bookstack.restartTriggers = [ theme ];

  # ---------- Authentik admin group → Admin role (declarative, idempotent) ----------
  # Fixes the chicken-and-egg problem: with AUTH_METHOD=oidc there is no
  # password login, so nobody could open the UI to set this up by hand.
  # Other roles (Editor, Viewer, custom ones) have no stable system name, so
  # map those in the UI: Settings → Roles → <role> → External Authentication IDs.
  systemd.services.bookstack-admin-mapping = {
    description = "Map the Authentik admin group to the BookStack Admin role";
    after = [ "bookstack-setup.service" "mysql.service" ];
    requires = [ "bookstack-setup.service" "mysql.service" ];
    wantedBy = [ "multi-user.target" ];
    serviceConfig.Type = "oneshot";
    # Runs as root: MariaDB's root@localhost also uses unix-socket auth.
    script = ''
      ${mysql} bookstack -e "UPDATE roles SET external_auth_id = '${adminGroup}' WHERE system_name = 'admin';"
    '';
  };
}

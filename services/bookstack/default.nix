{ config, pkgs, lib, ... }:

let
  domain = "docs.${config.unknin.domain}";
  secretsDir = "/var/secrets/bookstack";

  # Authentik group whose members become BookStack admins. BookStack matches
  # the "groups" claim against each role's "External Authentication IDs" field.
  adminGroup = "docs-admin";

  mysql = "${config.services.mysql.package}/bin/mysql";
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
    };

    # Every key becomes a BookStack .env variable. A key ending in _FILE is
    # read from that file at start-up (with the suffix dropped), which keeps
    # secrets out of the world-readable Nix store.
    settings = {
      APP_KEY_FILE = "${secretsDir}/app-key";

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
  ];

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

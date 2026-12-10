{ config, ... }:

# Bulwark: JMAP webmail (plus calendar and contacts) built for Stalwart.
# https://bulwarkmail.org/docs
#
# For now users sign in with their Stalwart (LDAP) password. SSO through
# Authentik comes later, once Stalwart's directory moves to OIDC.
let
  # Same name clients use for IMAP/SMTP. It points straight at the server
  # (not proxied by Cloudflare), so nginx sees real client IPs.
  domain = "mail.${config.unknin.domain}";
  stalwartUrl = "https://stalwart.${config.unknin.domain}";
  dataDir = "/var/lib/bulwark";
  port = 8089;
in
{
  virtualisation.oci-containers.containers.bulwark = {
    # Pinned so a rebuild never pulls a surprise upgrade. Releases:
    # https://github.com/bulwarkmail/webmail/releases
    image = "ghcr.io/bulwarkmail/webmail:1.22.2";
    autoStart = true;

    ports = [ "127.0.0.1:${toString port}:3000" ];

    # Everything Bulwark keeps lives here: admin config, the generated session
    # secret (in admin-state/; losing it signs everyone out), settings sync.
    volumes = [ "${dataDir}:/app/data" ];

    environment = {
      # Setting this skips the first-run setup wizard; config comes from here.
      JMAP_SERVER_URL = stalwartUrl;
      APP_NAME = "Unkn.In Mail";

      # SESSION_SECRET is left unset on purpose: Bulwark generates one into
      # /app/data/admin-state on first start and reuses it, so no secret has to
      # live in this repo or be copied around by hand.

      # Keep users' passwords, 2FA and app passwords manageable from Bulwark's
      # Settings > Security (Stalwart-specific features).
      STALWART_FEATURES = "true";

      # /admin: Stalwart admins sign in with their Stalwart account. No separate
      # Bulwark admin password exists, because ADMIN_PASSWORD is unset.
      STALWART_ADMIN_ACCESS = "auto";

      # One reverse proxy (nginx) sits in front, so trust one X-Forwarded-For hop.
      TRUSTED_PROXY_DEPTH = "1";

      # No update checks, telemetry, extension directory or favicon lookups
      # leaving the server.
      NO_THIRD_PARTY_TRAFFIC = "true";
    };
  };

  # The image runs as uid 1001, and a bind-mounted directory has to be
  # writable by it.
  systemd.tmpfiles.rules = [
    "d ${dataDir} 0750 1001 1001 -"
  ];

  services.nginx.virtualHosts.${domain} = {
    forceSSL = true;
    useACMEHost = config.unknin.domain;

    extraConfig = ''
      # Attachments; nginx's default is 1 MB. Matches Bulwark's docs.
      client_max_body_size 100m;
      add_header X-Robots-Tag "noindex, nofollow" always;
    '';

    locations."/" = {
      proxyPass = "http://127.0.0.1:${toString port}";
      proxyWebsockets = true;

      # Bulwark uses these for redirects, secure cookies and the client IP it
      # passes on to Stalwart (failed-login counting).
      extraConfig = ''
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto $scheme;
      '';
    };
  };
}

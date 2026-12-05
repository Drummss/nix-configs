{ config, pkgs, lib, ... }:

let
  domain = "git.unkn.in";
  port = 7511;
  stateDir = "/var/lib/forgejo";

  authentik = {
    name = "authentik";   # must match the /user/oauth2/<name>/callback path
    discoveryUrl = "https://auth.unkn.in/application/o/forgejo/.well-known/openid-configuration";
    clientId = "paQeVKvcfENdgcZwATT4t5Ger5hi5hUzUHSAsZpH";
    secretFile = "/var/secrets/forgejo/forgejo-authentik";
    userGroup = "git-user";
    adminGroup = "git-admin";
  };

  cfg = config.services.forgejo;
  forgejoExe = lib.getExe cfg.package;
in
{
  # ---------- Linux user ----------
  # The module only creates its own user when user = "forgejo"; with "git" we declare it.
  users.users.git = {
    isSystemUser = true;
    group = "git";
    home = stateDir;
    useDefaultShell = true;
    description = "Forgejo";
  };
  users.groups.git = { };

  # ---------- Forgejo ----------
  services.forgejo = {
    enable = true;
    package = pkgs.forgejo;
    user = "git";
    group = "git";
    inherit stateDir;

    database = {
      type = "postgres";
      createDatabase = true;
      name = "git";
      user = "git";
    };

    lfs.enable = true;

    dump = {
      enable = true;
      interval = "04:00";
      backupDir = "/var/backup/forgejo";
      type = "tar.zst";
    };

    settings = {
      DEFAULT.APP_NAME = "unkn.in git";

      server = {
        DOMAIN = domain;
        ROOT_URL = "https://${domain}/";
        HTTP_ADDR = "127.0.0.1";
        HTTP_PORT = port;
        PROTOCOL = "http";
        SSH_DOMAIN = domain;
        SSH_PORT = 22;
        LANDING_PAGE = "login";
      };

      service = {
        DISABLE_REGISTRATION = false;
        ALLOW_ONLY_EXTERNAL_REGISTRATION = true;   # accounts only via Authentik
        SHOW_REGISTRATION_BUTTON = false;
        REQUIRE_SIGNIN_VIEW = true;                # nothing visible without logging in
      };

      oauth2_client = {
        ENABLE_AUTO_REGISTRATION = true;
        ACCOUNT_LINKING = "auto";
        USERNAME = "nickname";   # Authentik username
        UPDATE_AVATAR = true;
      };

      openid = {
        ENABLE_OPENID_SIGNIN = false;
        ENABLE_OPENID_SIGNUP = false;
      };

      session.COOKIE_SECURE = true;
      repository.DEFAULT_PRIVATE = "private";
      actions.ENABLED = true;

      "repository.upload".FILE_MAX_SIZE = 2048;   # MB
      attachment.MAX_SIZE = 2048;                 # MB, release assets
    };
  };

  services.forgejo-runner = {
    package = pkgs.forgejo-runner;
    instances.singularity = {
      enable = true;
      settings = {
        runner = {
          capacity = 1;   # one Godot export at a time
          labels = [
            "godot:docker://godot-ci:4.8-rc1"
            "docker:docker://node:20-bookworm"
          ];
        };
        container.force_pull = false;   # use the locally built godot-ci image
        server.connections.default = {
          url = "https://git.unkn.in/";
          uuid = "4cd64a78-c883-4fef-910a-92a6a085d2fc";   # not secret
        };
      };
      secrets.server.connections.default.token_url = "/var/secrets/forgejo/forgejo-runner-token";
    };
  };

  systemd.services.forgejo.unitConfig.RequiresMountsFor = [ stateDir ];

  # ---------- Authentik login source (declarative, idempotent) ----------
  systemd.services.forgejo-authentik-source = {
    description = "Create/update the Authentik OIDC source in Forgejo";
    after = [ "forgejo.service" "authentik.service" ];
    wants = [ "authentik.service" ];
    requires = [ "forgejo.service" ];
    wantedBy = [ "multi-user.target" ];
    environment = removeAttrs config.systemd.services.forgejo.environment [ "PATH" ];
    path = [ cfg.package pkgs.gawk pkgs.git pkgs.curl ];
    serviceConfig = {
      Type = "oneshot";
      User = cfg.user;
      Group = cfg.group;
      WorkingDirectory = stateDir;
    };
    script = ''
      set -eu
      for _ in $(seq 60); do
        curl -fsS -o /dev/null --max-time 5 ${authentik.discoveryUrl} && break
        sleep 2
      done

      secret="$(cat ${authentik.secretFile})"
      args=(
        --name ${authentik.name}
        --provider openidConnect
        --key ${authentik.clientId}
        --secret "$secret"
        --auto-discover-url ${authentik.discoveryUrl}
        --scopes "openid email profile"
        --group-claim-name groups
        --required-claim-name groups
        --required-claim-value ${authentik.userGroup}
        --admin-group ${authentik.adminGroup}
        --skip-local-2fa
      )
      id="$(${forgejoExe} admin auth list | awk '$2 == "${authentik.name}" { print $1 }')"
      if [ -z "$id" ]; then
        ${forgejoExe} admin auth add-oauth "''${args[@]}"
      else
        ${forgejoExe} admin auth update-oauth --id "$id" "''${args[@]}"
      fi
    '';
  };

  # ---------- nginx ----------
  services.nginx.virtualHosts.${domain} = {
    forceSSL = true;
    useACMEHost = config.unknin.domain;
    locations."/" = {
      proxyPass = "http://127.0.0.1:${toString port}";
      proxyWebsockets = true;
      extraConfig = ''
        client_max_body_size 2G;
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto $scheme;
      '';
    };
  };

  # ---------- SSH ----------
  # If you restrict logins, let the git user in:
  # services.openssh.settings.AllowUsers = [ "drummss" "git" ];
}
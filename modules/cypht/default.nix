{ config, lib, pkgs, ... }:

let
  inherit (lib)
    mkEnableOption
    mkIf
    mkOption
    types
    ;

  cfg = config.services.cypht;

  boolString = value:
    if value then "true" else "false";

  packageRoot =
    "${cfg.package}/${cfg.package.appSubdir or "share/php/cypht"}";

  smtpTls =
    if cfg.smtp.security == "tls" then
      "tls"
    else
      "starttls";

  # These values are used twice:
  #
  # 1. while config_gen.php builds the generated Cypht site
  # 2. at runtime in the PHP-FPM environment
  #
  # Keeping one attrset for both prevents the generated site and runtime
  # configuration from drifting apart.
  baseEnvironment = {
    APP_NAME = cfg.appName;

    ENABLE_DEBUG = boolString cfg.debug;
    LOG_LEVEL = cfg.logLevel;

    SESSION_TYPE = "PHP";

    # Phase 1:
    # authenticate the Cypht login directly against Stalwart IMAP.
    AUTH_TYPE = "IMAP";

    IMAP_AUTH_NAME = cfg.imap.name;
    IMAP_AUTH_SERVER = cfg.imap.host;
    IMAP_AUTH_PORT = toString cfg.imap.port;
    IMAP_AUTH_TLS = boolString cfg.imap.tls;

    # Leave Sieve off for the initial deployment.
    # IMAP_AUTH_SIEVE_CONF_HOST = "";

    # Cypht uses the user's IMAP-login credentials for this default SMTP
    # server when AUTH_TYPE=IMAP.
    DEFAULT_SMTP_NAME = cfg.smtp.name;
    DEFAULT_SMTP_SERVER = cfg.smtp.host;
    DEFAULT_SMTP_PORT = toString cfg.smtp.port;
    DEFAULT_SMTP_TLS = smtpTls;
    DEFAULT_SMTP_NO_AUTH = boolString cfg.smtp.noAuth;

    USER_CONFIG_TYPE = "file";
    USER_SETTINGS_DIR = "${cfg.dataDir}/users";
    ATTACHMENT_DIR = "${cfg.dataDir}/attachments";

    DEFAULT_EMAIL_DOMAIN = cfg.defaultEmailDomain;
    AUTO_CREATE_PROFILE = "true";

    # We aren't using either cache backend yet.
    ENABLE_REDIS = "false";
    ENABLE_MEMCACHED = "false";

    # Keep normal encrypted persistent-settings behaviour.
    SINGLE_SERVER_MODE = "false";

    ALLOW_EXTERNAL_IMAGE_SOURCES =
      boolString cfg.allowExternalImages;

    FANCY_LOGIN =
      boolString cfg.fancyLogin;

    CYPHT_MODULES =
      lib.concatStringsSep "," cfg.modules;
  };

  # This is intentionally not suitable for secrets: values supplied here
  # become part of the Nix derivation/configuration.
  cyphtEnvironment =
    lib.filterAttrs (_: value: value != "") (
      baseEnvironment // cfg.extraEnvironment
    );

  exportEnvironment =
    lib.concatStringsSep "\n" (
      lib.mapAttrsToList
        (
          name: value:
          "export ${name}=${lib.escapeShellArg value}"
        )
        cyphtEnvironment
    );

  # PHP-FPM has special parsing rules for values such as false, true,
  # yes, no, on and off. Always quote Cypht environment strings.
  fpmQuote = value:
    let
      escaped = lib.replaceStrings
        [ "\\" "\"" ]
        [ "\\\\" "\\\"" ]
        value;
    in
    "\"${escaped}\"";

  fpmEnvironment =
    lib.concatStringsSep "\n" (
      lib.mapAttrsToList
        (name: value:
          "env[${name}] = ${fpmQuote value}"
        )
        cyphtEnvironment
    );

  /*
    Cypht requires scripts/config_gen.php to be run before deployment.

    Importantly, config_gen.php generates site/index.php and embeds APP_PATH
    into it. Therefore we can't build site/index.php in package.nix and then
    copy it somewhere else afterward.

    Instead:

       base Cypht package
             |
             v
       configuredSite derivation
             |
             +-- configuration
             +-- module selection
             +-- config_gen.php
             |
             v
       immutable generated site in /nix/store

    $out is already the final Nix store path while this builder runs, so
    config_gen.php embeds the correct APP_PATH.
  */
  configuredSite = pkgs.runCommand
    "cypht-site-${lib.getVersion cfg.package}"
    {
      nativeBuildInputs = [
        cfg.phpPackage
      ];
    }
    ''
      mkdir -p "$out"

      cp -a ${packageRoot}/. "$out/"

      # Files copied from another /nix/store path retain their read-only
      # permissions. config_gen.php needs to write dynamic.php, site.js,
      # site.css and site/index.php.
      chmod -R u+w "$out"

      # Cypht expects a .env file to exist at APP_PATH. Runtime settings are
      # supplied through the PHP-FPM environment instead, so this can remain
      # empty.
      : > "$out/.env"

      cd "$out"

      ${exportEnvironment}

      ${cfg.phpPackage}/bin/php ./scripts/config_gen.php
    '';

in
{
  options.services.cypht = {
    enable =
      mkEnableOption "Cypht webmail";

    package = mkOption {
      type = types.package;
      default = pkgs.cypht;
      defaultText = "pkgs.cypht";
      description = "Cypht package to deploy.";
    };

    phpPackage = mkOption {
      type = types.package;
      default = cfg.package.phpPackage or pkgs.php84;
      defaultText = "config.services.cypht.package.phpPackage";
      description = ''
        PHP package used both for generating the Cypht site and running
        PHP-FPM.
      '';
    };

    domain = mkOption {
      type = types.str;
      example = "cypht.example.com";
      description = "Hostname used for the Cypht web interface.";
    };

    appName = mkOption {
      type = types.str;
      default = "Cypht";
      description = "Application name displayed in the Cypht UI.";
    };

    defaultEmailDomain = mkOption {
      type = types.str;
      example = "example.com";
      description = ''
        Default email domain used when Cypht creates the user's initial
        sending profile.
      '';
    };

    dataDir = mkOption {
      type = types.str;
      default = "/var/lib/cypht";
      description = "Directory containing Cypht's writable state.";
    };

    user = mkOption {
      type = types.str;
      default = "cypht";
      description = "System user used by the Cypht PHP-FPM pool.";
    };

    group = mkOption {
      type = types.str;
      default = "nginx";
      description = "Group used by the Cypht PHP-FPM pool.";
    };

    imap = {
      name = mkOption {
        type = types.str;
        default = "IMAP";
        description = "Human-readable name for the IMAP account.";
      };

      host = mkOption {
        type = types.str;
        example = "mail.example.com";
        description = "IMAP server used both for login and mail access.";
      };

      port = mkOption {
        type = types.port;
        default = 993;
        description = "IMAP server port.";
      };

      tls = mkOption {
        type = types.bool;
        default = true;
        description = ''
          Use implicit TLS for IMAP. This should normally be enabled when
          using port 993.
        '';
      };
    };

    smtp = {
      name = mkOption {
        type = types.str;
        default = "SMTP";
        description = "Human-readable name for the SMTP account.";
      };

      host = mkOption {
        type = types.str;
        example = "mail.example.com";
        description = "SMTP submission server.";
      };

      port = mkOption {
        type = types.port;
        default = 465;
        description = "SMTP submission port.";
      };

      security = mkOption {
        type = types.enum [
          "tls"
          "starttls"
        ];

        default = "tls";

        description = ''
          SMTP transport security.

          "tls" is implicit TLS, normally port 465.
          "starttls" is STARTTLS, normally port 587.
        '';
      };

      noAuth = mkOption {
        type = types.bool;
        default = false;
        description = "Disable SMTP authentication.";
      };
    };

    fancyLogin = mkOption {
      type = types.bool;
      default = true;
      description = "Enable Cypht's fancy login page.";
    };

    allowExternalImages = mkOption {
      type = types.bool;
      default = false;
      description = ''
        Allow users to load external images embedded in email messages.
      '';
    };

    debug = mkOption {
      type = types.bool;
      default = false;
      description = "Enable Cypht debug mode.";
    };

    logLevel = mkOption {
      type = types.str;
      default = "WARNING";
      description = "Cypht logging level.";
    };

    modules = mkOption {
      type = types.listOf types.str;

      default = [
        "core"
        "contacts"
        "local_contacts"
        "imap"
        "smtp"
        "idle_timer"
        "desktop_notifications"
        "themes"
        "profiles"
        "imap_folders"
        "tags"
        "history"
        "saved_searches"
        "advanced_search"
        "highlights"
        "inline_message"
        "keyboard_shortcuts"
        "brute_force"
      ];

      description = ''
        Cypht module sets enabled when generating the production site.

        Changing this automatically rebuilds the generated Cypht site.
      '';
    };

    extraEnvironment = mkOption {
      type = types.attrsOf types.str;
      default = { };

      example = {
        DEFAULT_SETTING_TIMEZONE = "Europe/London";
      };

      description = ''
        Additional Cypht environment configuration.

        Do not put passwords, OAuth client secrets or other secrets here,
        because Nix configuration values are not secret.
      '';
    };

    uploadMaxSize = mkOption {
      type = types.str;
      default = "40M";
      description = "Maximum PHP upload size.";
    };

    postMaxSize = mkOption {
      type = types.str;
      default = "50M";
      description = "Maximum PHP POST body size.";
    };

    memoryLimit = mkOption {
      type = types.str;
      default = "256M";
      description = "PHP memory limit.";
    };

    nginx = {
      forceSSL = mkOption {
        type = types.bool;
        default = true;
        description = "Redirect HTTP requests to HTTPS.";
      };

      enableACME = mkOption {
        type = types.bool;
        default = false;
        description = ''
          Let this virtual host request its own ACME certificate.
        '';
      };

      useACMEHost = mkOption {
        type = types.nullOr types.str;
        default = null;
        example = "example.com";
        description = ''
          Existing ACME certificate to use for the Cypht virtual host.
        '';
      };
    };
  };

  config = mkIf cfg.enable {
    assertions = [
      {
        assertion =
          !(cfg.nginx.enableACME && cfg.nginx.useACMEHost != null);

        message = ''
          services.cypht.nginx.enableACME and
          services.cypht.nginx.useACMEHost cannot both be set.
        '';
      }
    ];

    users.users.${cfg.user} = {
      isSystemUser = true;
      group = cfg.group;

      home = cfg.dataDir;
      createHome = true;
    };

    systemd.tmpfiles.rules = [
      "d ${cfg.dataDir} 0750 ${cfg.user} ${cfg.group} - -"
      "d ${cfg.dataDir}/users 0750 ${cfg.user} ${cfg.group} - -"
      "d ${cfg.dataDir}/attachments 0750 ${cfg.user} ${cfg.group} - -"
    ];

    services.phpfpm.pools.cypht = {
      user = cfg.user;
      group = cfg.group;

      phpPackage = cfg.phpPackage;

      # NixOS turns these into env[NAME] entries in the PHP-FPM pool.
      # NOTE: THIS IS BROKEN
      # phpEnv = cyphtEnvironment;

      extraConfig = fpmEnvironment;

      settings = {
        "listen.owner" = "nginx";
        "listen.group" = cfg.group;
        "listen.mode" = "0660";

        "pm" = "dynamic";
        "pm.max_children" = 8;
        "pm.start_servers" = 2;
        "pm.min_spare_servers" = 1;
        "pm.max_spare_servers" = 3;
        "pm.max_requests" = 500;

        "php_admin_value[error_log]" = "stderr";
        "php_admin_flag[log_errors]" = true;
        "catch_workers_output" = true;
      };

      phpOptions = ''
        upload_max_filesize = ${cfg.uploadMaxSize}
        post_max_size = ${cfg.postMaxSize}
        memory_limit = ${cfg.memoryLimit}
      '';
    };

    services.nginx.enable = true;

    services.nginx.virtualHosts.${cfg.domain} = {
      inherit (cfg.nginx)
        forceSSL
        enableACME
        useACMEHost
        ;

      root = "${configuredSite}/site";

      extraConfig = ''
        index index.php;
        client_max_body_size ${cfg.postMaxSize};
      '';

      locations."/" = {
        tryFiles = "$uri $uri/ /index.php?$query_string";
      };

      # Only Cypht's generated front controller needs to be executable.
      locations."= /index.php" = {
        extraConfig = ''
          include ${config.services.nginx.package}/conf/fastcgi_params;

          fastcgi_param SCRIPT_FILENAME ${configuredSite}/site/index.php;
          fastcgi_param SCRIPT_NAME /index.php;

          fastcgi_pass unix:${config.services.phpfpm.pools.cypht.socket};
        '';
      };

      # Don't allow arbitrary PHP files from the generated asset tree to
      # become execution endpoints.
      locations."~ \\.php$" = {
        extraConfig = ''
          return 404;
        '';
      };

      locations."~ /\\." = {
        extraConfig = ''
          deny all;
          return 404;
        '';
      };
    };
  };
}
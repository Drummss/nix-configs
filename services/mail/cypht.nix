{ config, pkgs, lib, ... }:
{
  services.cypht = {
    enable = true;

    domain = "cypht.unkn.in";
    appName = "Webmail";

    defaultEmailDomain = "unkn.in";

    imap = {
      name = "Stalwart";
      host = "mail.unkn.in";
      port = 993;
      tls = true;
    };

    smtp = {
      name = "Stalwart";
      host = "mail.unkn.in";

      # Prefer implicit TLS if you already expose Stalwart submission on 465.
      port = 465;
      security = "tls";

      noAuth = false;
    };

    nginx.useACMEHost = config.unknin.domain;

    extraEnvironment = {
      DEFAULT_SETTING_TIMEZONE = "Europe/London";
    };
  };
}
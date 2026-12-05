{ config, lib, ... }:
with import ../../lib/nginx.nix;
let
  dom = config.unknin.domain;
  grafanaPort = 7500;
in {
  services.grafana = {
    enable = true;
    dataDir = "/var/lib/grafana";
    settings = {
      server = {
        http_addr = "0.0.0.0";
        http_port = grafanaPort;
      };
      security = {
        admin_user = "drummss";
        admin_password = "$__file{/var/secrets/grafana/admin-password.txt}";
        secret_key = "$__file{/var/secrets/grafana/secret-key.txt}";
      };
    };
    provision = {
      enable = true;
      datasources.settings.datasources = [
        {
          name = "Prometheus";
          url = "http://127.0.0.1:7501/";
          type = "prometheus";
          isDefault = true;
        }
      ];
    };
  };

  services.nginx.virtualHosts."grafana.${dom}" = lib.mkMerge [
    (mkProxyConfig dom "http://127.0.0.1:${toString grafanaPort}/")
    {
      locations."/" = {
        extraConfig = ''
          proxy_set_header X-Real-IP $remote_addr;
          proxy_set_header Host $host;
          proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
          proxy_set_header X-Forwarded-Proto $scheme;
          proxy_redirect off;
          proxy_buffering off;
          proxy_request_buffering off;
        '';
      };
    }
  ];
}

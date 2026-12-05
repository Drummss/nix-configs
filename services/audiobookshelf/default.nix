{ config, lib, ... }:
with import ../../lib/nginx.nix;
let
  dom = config.unknin.domain;
  port = 7060;
in {
  services.audiobookshelf = {
    enable = true;
    host = "0.0.0.0";
    inherit port;
  };

  services.nginx.virtualHosts."kiku.${dom}" = lib.mkMerge [
    (mkProxyConfig dom "http://127.0.0.1:${toString port}/")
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

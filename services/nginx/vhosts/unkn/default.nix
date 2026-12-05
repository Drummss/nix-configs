{ lib, config, ... }:
let
  dom = config.unknin.domain;
in {
  services.nginx.virtualHosts."${dom}" = {
    forceSSL = true;
    useACMEHost = dom;

    locations."/" = {
      root = ./html;
      index = "index.html";
    };
  };
}

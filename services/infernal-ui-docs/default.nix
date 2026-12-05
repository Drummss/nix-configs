{ lib, config, ... }:
let
  dom = "infernal-ui.com";
  cfg = config.services.infernal-ui-docs;
in {
  # The module itself is in modules/infernal-ui-docs.
  services.infernal-ui-docs.enable = true;

  services.nginx.virtualHosts."${dom}" = {
    useACMEHost = dom;
    forceSSL = true;

    root = cfg.package;

    extraConfig = ''
      try_files $uri $uri/ /index.html;
    '';
  };
}

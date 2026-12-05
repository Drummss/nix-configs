{ config, ... }:
with import ../../../lib/nginx.nix;
let
  dom = "pandabot.one";
in {
  services.nginx.virtualHosts."${dom}" = mkProxyConfig dom "http://127.0.0.1:7801/";
  services.nginx.virtualHosts."www.${dom}" = mkProxyConfig dom "http://127.0.0.1:7801/";
}

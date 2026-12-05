# Shared nginx helpers. Use with: `with import <path-to>/lib/nginx.nix;`
{
  # A TLS vhost that proxies everything to `endpoint`, using the wildcard
  # certificate issued for `domain` (see services/nginx/certs.nix).
  mkProxyConfig = domain: endpoint: {
    locations."/" = {
      proxyPass = endpoint;
      proxyWebsockets = true;
    };
    useACMEHost = domain;
    forceSSL = true;
  };
}

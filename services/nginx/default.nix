# nginx itself, the TLS certificates, and sites with no service of their own.
# A site that fronts a service lives next to that service in services/<app>/.
{ ... }:
{
  imports = [
    ./certs.nix
    ./vhosts/unkn
    ./vhosts/foundry.nix
    ./vhosts/singularity.nix
    # ./vhosts/anteres.nix
  ];

  services.nginx = {
    enable = true;
    enableReload = true;
  };

  networking.firewall.allowedTCPPorts = [ 80 443 ];
}

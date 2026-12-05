# Edit this configuration file to define what should be installed on
# your system.  Help is available in the configuration.nix(5) man page
# and in the NixOS manual (accessible by running ‘nixos-help’).

{ config, pkgs, lib, ... }: {
  imports = [
    ./users.nix
    ./hardware-configuration.nix
    ./network-configuration.nix
    ../../common

    # Reusable building blocks (they only declare options).
    ../../modules

    # What actually runs on this host. A directory import means its default.nix.
    # ../../services/audiobookshelf
    ../../services/authentik
    ../../services/bookstack
    ../../services/bots
    ../../services/databases
    ../../services/fail2ban.nix
    ../../services/forgejo
    # ../../services/gh-runner
    ../../services/headscale
    ../../services/infernal-ui-docs
    ../../services/mail
    # ../../services/matrix
    ../../services/monitoring
    ../../services/nextcloud
    ../../services/nginx
    ../../services/ovenmediaengine
    ../../services/pelican
    # ../../services/pterodactyl/panel
    # ../../services/pterodactyl/wings
    ../../services/ssh.nix
    ../../services/verdaccio
    ../../services/vscode
  ];

  system.stateVersion = "26.05";

  # Use the GRUB 2 boot loader.
  boot.loader.grub = {
    enable = true;
    devices = [ "/dev/nvme0n1" ];
    configurationLimit = 5;
    efiSupport = true;
    efiInstallAsRemovable = true;
  };
  boot.loader.efi.efiSysMountPoint = "/boot";

  local.zfs.encryptedDatasets = [
    "zroot"
    "zstorage"
  ];

  environment.systemPackages = [
    pkgs.arion 
    pkgs.jetbrains-toolbox 
  ];

  virtualisation.docker = {
    enable = true;
    storageDriver = "zfs";
  };

  nixpkgs.config.permittedInsecurePackages = [
    "openssl-1.1.1u"
    "nodejs-20.20.2"
  ];

  virtualisation.oci-containers.backend = "docker";

  # Enable KSM because the MC servers share a lot of data
  hardware.ksm.enable = true;

  # Enable rsyslog
  services.rsyslogd.enable = true;
  services.rsyslogd.extraConfig = "*.* @127.0.0.1:6514;RSYSLOG_SyslogProtocol23Format";

  programs.nix-ld.enable = true;

  # Rotate logs with cron
  services.cron.enable = true;
  services.cron.systemCronJobs = [
    "0 4 * * * journalctl --vacuum-time=7d"
  ];
}

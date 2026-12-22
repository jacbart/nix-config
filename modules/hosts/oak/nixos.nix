{
  config,
  inputs,
  lib,
  ...
}:
{
  nixosHosts.oak = {
    username = "ratatoskr";
    modules = [
      config.flake.modules.nixos.core
      (inputs.nixpkgs + "/nixos/modules/virtualisation/digital-ocean-image.nix")
      ../../nixos/security/acme-proxy.nix
      config.flake.modules.nixos.profileFail2ban
      config.flake.modules.nixos.profileOnlinePersonal
      config.flake.modules.nixos.profileMailrelay
      (
        { pkgs, ... }:
        let
          lm = import ../../nixos/services/mk-leadership-matrix-package.nix { inherit pkgs inputs; };
        in
        {
          services.leadership-matrix.package = lm [
            "systemd"
            "zfs"
            "smart"
          ];

          virtualisation.digitalOceanImage.compressionMethod = "bzip2";
          networking = {
            firewall = {
              enable = true;
              allowedTCPPorts = [
                80
                443
                25
              ];
              allowedUDPPorts = [ ];
            };
          };

          services.openssh = {
            ports = [ 3048 ];
            settings.PasswordAuthentication = lib.mkForce false;
            # Also off: PAM would otherwise still take passwords this way.
            settings.KbdInteractiveAuthentication = lib.mkForce false;
            # Keys only; deploys log in as root (see flake/deploy.nix).
            settings.PermitRootLogin = lib.mkForce "prohibit-password";
          };
          time.timeZone = lib.mkForce "Europe/Berlin";

          swapDevices = [
            {
              device = "/swap/swapfile";
              size = 1024 * 2; # 2GB
            }
          ];
        }
      )
      ../../nixos/services/anubis.nix
      ./nginx.nix
      ../shared/distributed-builds.nix
      ../../nixos/services/dns.nix
      ../../nixos/services/cloudflare-dns.nix
    ];
  };
}

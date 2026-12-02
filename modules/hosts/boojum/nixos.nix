{
  config,
  inputs,
  lib,
  ...
}:
{
  nixosHosts.boojum = {
    username = "meep";
    desktop = "niri";
    modules = [
      config.flake.modules.nixos.core
      inputs.nixos-hardware.nixosModules.lenovo-thinkpad-x1-6th-gen
      ../../nixos/hardware/systemd-boot.nix
      ../../nixos/security/acme-hostname.nix
      config.flake.modules.nixos.profileWorkstationMedia
      ../../nixos/services/flatpak.nix
      config.flake.modules.nixos.profileOnlinePersonal
      config.flake.modules.nixos.profileAtticWatchStore
      ../../nixos/services/dns.nix
      ../../nixos/apps/ghostty.nix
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

          environment.systemPackages = [
            pkgs.uucp
            pkgs.gparted
          ];

          boot = {
            initrd = {
              availableKernelModules = [
                "xhci_pci"
                "nvme"
                "usb_storage"
                "sd_mod"
              ];
              kernelModules = [ ];
            };
            kernelModules = [ "kvm-intel" ];
            extraModulePackages = [ ];
            kernelParams = [
              "resume_offset=533760"
              "nosgx"
            ];
            supportedFilesystems = lib.mkForce [ "btrfs" ];
            kernelPackages = pkgs.linuxPackages_latest;
            resumeDevice = "/dev/disk/by-label/nixos";
          };

          networking.useDHCP = lib.mkDefault true;

          hardware.cpu.intel.updateMicrocode = lib.mkForce true;

          # Carried over from the removed ./remote-builder.nix import. These were
          # bundled into the shared builder module but are not builder-specific:
          # min-free/max-free are this host's only automatic store GC, and
          # @wheel's nix trusted-user status came from there too (the builder
          # module is gone — boojum is no longer a build target, see vars.nix).
          services.openssh.settings.KbdInteractiveAuthentication = false;
          nix.settings = {
            trusted-users = [ "@wheel" ];
            min-free = 10 * 1024 * 1024;
            max-free = 50 * 1024 * 1024;
          };
          systemd.services.nix-daemon.serviceConfig = {
            MemoryAccounting = true;
            MemoryMax = "90%";
            OOMScoreAdjust = 500;
          };
        }
      )
      ./disks.nix
      ./virt.nix
      ../shared/distributed-builds.nix
    ];
  };
}

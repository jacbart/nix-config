{
  config,
  inputs,
  lib,
  ...
}:
{
  nixosHosts.cork = {
    username = "meep";
    desktop = "niri";
    modules = [
      config.flake.modules.nixos.core
      ../../nixos/hardware/systemd-boot.nix
      ../../nixos/hardware/nvidia-3060ti.nix
      ../../nixos/hardware/hardwarekey.nix
      ../../nixos/security/acme-hostname.nix
      # Secondary user: configurations.nix only auto-imports nixos/users/<username>,
      # which is meep here, so taylor has to be listed explicitly.
      ../../nixos/users/taylor
      config.flake.modules.nixos.profileWorkstationMedia
      ../../nixos/services/flatpak.nix
      config.flake.modules.nixos.profileOnlinePersonal
      config.flake.modules.nixos.profileAtticWatchStore
      ../../nixos/services/dns.nix
      ../../nixos/apps/ghostty.nix
      ../../nixos/apps/steam.nix
      ../../nixos/apps/gaming.nix
      ../../nixos/apps/sunshine.nix
      ../../nixos/services/cbm-lens.nix
      ./gaming.nix
      ./avahi.nix
      ./virtual-display.nix
      ./remote-builder.nix
      ../shared/distributed-builds.nix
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
            "nvidia"
          ];

          # nginx serves this host's web UIs on three names off one cert:
          # cork.meep.sh (the dashboard), sunshine.meep.sh and cbm.meep.sh.
          # Declared here rather than in any one app module so reachability
          # does not depend on which of them happens to be imported — the
          # tailscale module only opens UDP 41641.
          networking.firewall.allowedTCPPorts = [
            80
            443
          ];

          # CBM Lens is a home-manager *user* service, so without lingering it
          # — and cbm.meep.sh — only exist while meep has a session open on
          # cork.
          users.users.meep.linger = true;

          # virtualisation
          programs.virt-manager.enable = true;
          users.groups.libvirtd.members = [ "meep" ];
          virtualisation.libvirtd.enable = true;
          virtualisation.spiceUSBRedirection.enable = true;

          boot = {
            kernel.sysctl = {
              "vm.max_map_count" = 16777216;
              "fs.file-max" = 524288;
            };
            initrd = {
              availableKernelModules = [
                "nvme"
                "usb_storage"
              ];
              kernelModules = [ ];
            };
            kernelPackages = pkgs.linuxPackages_6_18;
            kernelModules = [ "kvm-amd" ];
            extraModulePackages = [ ];
            kernelParams = [
              "resume_offset=533760"
              "nosgx"
            ];
            supportedFilesystems = lib.mkForce [ "btrfs" ];
            resumeDevice = "/dev/disk/by-label/nixos";
          };

          # filesystem
          services.btrfs.autoScrub = {
            enable = true;
            interval = "monthly";
            fileSystems = [ "/" ];
          };

          # swap
          zramSwap = {
            enable = true;
            memoryMax = 16 * 1024 * 1024 * 1024; # 16 GB ZRAM
            swapDevices = 2;
            priority = 10;
          };

          networking.useDHCP = lib.mkDefault true;

          # cork sits on the same LAN that maple advertises as a Tailscale
          # subnet route. Accepting it installs `192.168.0.0/24 dev tailscale0`
          # into tailscale's routing table (consulted before main), so local
          # traffic (e.g. Sunshine/Moonlight from the Steam Deck) hairpins
          # through maple instead of going direct via enp39s0. Only accept
          # DNS, not subnet routes.
          services.tailscale.extraUpFlags = [ "--accept-dns" ];

          # cpu
          hardware.cpu.amd.updateMicrocode = lib.mkForce true;
        }
      )
      ./disks.nix
    ];
  };
}

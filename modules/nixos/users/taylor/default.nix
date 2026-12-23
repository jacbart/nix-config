# Taylor's system account. Unlike the other user modules here this one is NOT
# picked up automatically by `modules/configurations.nix` — that only imports
# `nixos/users/<nixosHosts.<host>.username>`, and taylor is a secondary user.
# Hosts that want him must import this module explicitly (see hosts/cork/nixos.nix).
{
  config,
  pkgs,
  ...
}:
let
  ifExists = groups: builtins.filter (group: builtins.hasAttr group config.users.groups) groups;
  username = "taylor";
in
{
  sops.secrets."${username}-password".neededForUsers = true;
  users.mutableUsers = false;

  users.users.${username} = {
    description = "Taylor";
    extraGroups = [
      "input"
      "networkmanager"
      "users"
      "wheel"
    ]
    ++ ifExists [
      "docker"
      "git"
      "media"
      "managable"
      "libvirtd"
      "incus-admin"
    ];
    hashedPasswordFile = config.sops.secrets."${username}-password".path;
    homeMode = "0755";
    isNormalUser = true;
    openssh.authorizedKeys.keys = [
      "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIJGtabmMEf+H71JDz9kIBfDuw1lywVzvHyBGq3mL1Cmv taylor"
    ];
    # Everything else comes from home-manager (home/users/taylor), same as meep.
    packages = [ pkgs.home-manager ];
    shell = pkgs.zsh;
  };

  nix.settings.trusted-users = [ username ];

  # home-manager writes generations under per-user/<name>; the dir is not created
  # for secondary users the way it is for the host's primary one.
  systemd.tmpfiles.rules = [
    "d /nix/var/nix/profiles/per-user/${username} 0755 ${username} root"
  ];
}

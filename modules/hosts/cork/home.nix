{ config, ... }:
{
  homeHosts."meep@cork" = {
    system = "x86_64-linux";
    shellProfile = "dev-heavy";
    modules = [
      config.flake.modules.homeManager.core
      ../../home/shell/default.nix
      ../../home/users/meep/default.nix
      ../../home/desktop/default.nix
      ../../home/apps/aerc.nix
      ../../home/apps/ai/codebase-memory.nix
      # ../../home/apps/lan-mouse.nix
      ../../home/apps/gaming.nix
      ../../home/users/meep/hosts/cork.nix
    ];
  };
}

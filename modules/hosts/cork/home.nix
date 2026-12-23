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

  # Terminal-only, so neither home/desktop nor home/shell is imported — the
  # latter is meep's fleet SSH config, see home/users/taylor/default.nix.
  # (`desktop`/`shellProfile` still resolve from the registry; nothing reads
  # them without those modules.)
  homeHosts."taylor@cork" = {
    system = "x86_64-linux";
    modules = [
      config.flake.modules.homeManager.core
      ../../home/users/taylor/default.nix
    ];
  };
}

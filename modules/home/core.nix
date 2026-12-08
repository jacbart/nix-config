# Home Manager Core Module - Dendritic Pattern
# Exports core Home-Manager configuration as flake.modules.homeManager.core

{ ... }:
{
  flake.modules.homeManager.core =
    {
      inputs,
      lib,
      pkgs,
      vars,
      stateVersion,
      username,
      hostname,
      overlays,
      ...
    }@hmConfig:
    let
      inherit (pkgs.stdenv.hostPlatform) isDarwin isLinux;
    in
    {
      imports = [ ./core/sops.nix ];

      # Wayland / GUI apps do not source /etc/set-environment; systemd --user must see
      # SSH_AUTH_SOCK so ssh, git, IDEs share one agent (NixOS ssh-agent uses %t/ssh-agent).
      systemd.user.sessionVariables = lib.mkIf isLinux {
        SSH_AUTH_SOCK = "%t/ssh-agent";
      };

      home = {
        activation.report-changes = hmConfig.config.lib.dag.entryAnywhere ''
          ${pkgs.nvd}/bin/nvd diff $oldGenPath $newGenPath
        '';
        homeDirectory = if isDarwin then "/Users/${username}" else "/home/${username}";
        sessionPath = [ "$HOME/.local/bin" ];
        inherit stateVersion username;
      };

      news.display = "silent";

      xdg.userDirs.setSessionVariables = true;

      nixpkgs = {
        overlays = lib.attrValues overlays;
        config = {
          allowUnfree = true;
          permittedInsecurePackages = [
            "electron-39.8.10"
            "pnpm-9.15.9"
          ];
        };
      };

      nix = {
        package = pkgs.lixPackageSets.stable.lix;
        registry = lib.mapAttrs (_: value: { flake = value; }) inputs;
        settings = {
          trusted-users = [
            username
            "root"
          ];
          auto-optimise-store = true;
          experimental-features = [
            "nix-command"
            "flakes"
          ];
          allowed-uris = vars.nixAllowedUris;
          keep-outputs = true;
          keep-derivations = true;
          warn-dirty = false;
          substituters = vars.nixSubstitutersPublic;
          trusted-substituters = vars.nixSubstitutersPublic;
          trusted-public-keys = vars.nixTrustedPublicKeysPublic;
        };
      };
    };
}

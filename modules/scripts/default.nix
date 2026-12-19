{
  pkgs ? (import ../nixpkgs.nix) { },
  inputs,
}:
let
  inherit (pkgs) lib;
  # ff (github:jacbart/ff) is a flake input rather than a nixpkgs attribute, so
  # the scripts that pick with it have to be handed the derivation explicitly.
  ff = inputs.ff.packages.${pkgs.stdenv.hostPlatform.system}.default;
in
{
  add-zim = pkgs.callPackage ./add-zim { inherit ff; };
  br = pkgs.callPackage ./br { };
  unicroninit = pkgs.callPackage ./unicroninit { };
  brightness = pkgs.callPackage ./brightness { };
  gitclean = pkgs.callPackage ./gitclean { };
  journal = pkgs.callPackage ./journal { };
  upload-to-cache = pkgs.callPackage ./upload-to-cache { };
  volume = pkgs.callPackage ./volume { };
  install-system = pkgs.callPackage ./install-system { };
  summarize-commit = pkgs.callPackage ./summarize-commit { };
  hx-go-tags = pkgs.callPackage ./hx-go-tags { };
  apex-impls = pkgs.callPackage ./apex-impls { inherit ff; };
  resolve = pkgs.callPackage ./resolve { };
}
// lib.optionalAttrs pkgs.stdenv.hostPlatform.isLinux {
  # moonlight-embedded, evsieve, and brightnessctl are Linux-only
  # (meta.platforms), so `nix flake check` fails evaluating these on darwin.
  moonlight-ash = pkgs.callPackage ./moonlight-ash { };
  uconsole-screen = pkgs.callPackage ./uconsole-screen { };
  uconsole-gamepad = pkgs.callPackage ./uconsole-gamepad { };
}

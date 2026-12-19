{
  pkgs,
  ff,
  ...
}:
let
  name = builtins.baseNameOf (builtins.toString ./.);
in
pkgs.writeShellApplication {
  inherit name;
  runtimeInputs = [
    ff
  ]
  ++ (with pkgs; [
    ripgrep
    gawk
    coreutils
  ]);
  text = builtins.readFile ./${name}.sh;
}

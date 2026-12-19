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
    coreutils-full
    xh
    gum
    htmlq
  ]);
  text = builtins.readFile ./${name}.sh;
}

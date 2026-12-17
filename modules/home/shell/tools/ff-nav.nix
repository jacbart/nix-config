{
  pkgs,
  lib,
  config,
  inputs,
  ...
}:
# ff-nav — fuzzy file navigator, shipped as a second binary by the ff flake
# (github:jacbart/ff) and built on its library, so navigating a directory swaps
# the item list in process instead of re-exec'ing a shell loop.
# tmux: prefix+C-f (display-popup, see tmux.nix). zsh: plain C-f (widget below).
let
  system = pkgs.stdenv.hostPlatform.system;
  # Same derivation as zsh.nix's `ff`: one package, two binaries.
  ff = inputs.ff.packages.${system}.default;
in
{
  # Also covers the `lite` profile, which never imports zsh.nix.
  home.packages = [ ff ];

  # Plain C-f runs it inline in the current terminal (no tmux). Same /dev/tty +
  # reset-prompt shape as the sesh-sessions widget in zsh.nix. Guarded because
  # the `lite` shell profile pulls this module in without zsh.
  programs.zsh.initContent = lib.mkIf config.programs.zsh.enable (
    lib.mkAfter ''
      # ff-nav (C-f): fuzzy navigate + open; the "." entry cds this shell.
      function ff-nav-widget() {
        local cdfile dir
        cdfile=$(${lib.getExe' pkgs.coreutils-full "mktemp"})
        {
          exec </dev/tty
          FF_NAV_CD_FILE=$cdfile ${ff}/bin/ff-nav
        }
        dir=$(<"$cdfile")
        command rm -f "$cdfile"
        [[ -n $dir && -d $dir ]] && builtin cd -- "$dir"
        zle reset-prompt
      }
      zle -N ff-nav-widget
      bindkey -M emacs '^F' ff-nav-widget
      bindkey -M viins '^F' ff-nav-widget
      bindkey -M vicmd '^F' ff-nav-widget
      bindkey -M hxins '^F' ff-nav-widget
    ''
  );
}

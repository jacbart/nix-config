{
  pkgs,
  lib,
  config,
  desktop,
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
  #
  # viu and chafa both render images into ff-nav's preview pane; it picks chafa
  # first when both are installed. viu is the cheap one — pure Rust, so past
  # glibc and gcc-lib (on every host already) it adds a couple of MiB. chafa
  # renders noticeably better and handles SVG/AVIF/JXL, but pulls librsvg,
  # pango, cairo and gdk-pixbuf behind it: ~145 MiB of closure that a desktop
  # has paid for anyway and a headless box has not. So viu everywhere, chafa
  # where it is free, and desktops end up on the better renderer by themselves.
  home.packages = [
    ff
    pkgs.viu
  ]
  ++ lib.optional (desktop != null) pkgs.chafa;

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

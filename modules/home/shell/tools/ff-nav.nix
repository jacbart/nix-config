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
# Bound to plain C-f in zsh (widget below), inline in whatever pane or terminal
# you are in; tmux.nix forwards prefix+C-f to the same key.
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

  # The widget ships with ff now (shell/ff-nav.zsh in the repo, installed to
  # $out/share/ff), so source it rather than keep a second copy here to drift.
  # It runs ff-nav inline in the current pane, never in a popup, with the same
  # /dev/tty + reset-prompt shape as the sesh-sessions widget in zsh.nix --
  # which is what keeps "cd here" silent: ff-nav writes the path to
  # $FF_NAV_CD_FILE for this shell to act on, where a popup has no shell to
  # report back to and falls back to typing `cd <dir>` into the pane.
  #
  # The shipped file calls `ff-nav` and `mktemp` off PATH rather than by store
  # path, which is fine here: `ff` is in home.packages above and coreutils is on
  # every host. It binds emacs/viins/vicmd; hxins is local to this config
  # (zsh-helix-mode, from zsh.nix's zplug list) so it stays below.
  #
  # Guarded because the `lite` shell profile pulls this module in without zsh.
  programs.zsh.initContent = lib.mkIf config.programs.zsh.enable (
    lib.mkAfter ''
      source ${ff}/share/ff/ff-nav.zsh
      bindkey -M hxins '^F' ff-nav-widget
    ''
  );
}

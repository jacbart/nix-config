# codebase-memory-mcp — install the binary and keep its coordination daemon warm.
#
# The daemon owns the background watcher (auto re-indexes git projects), shared
# indexing jobs, and CBM Lens (the loopback graph UI, 127.0.0.1:9749).
#
# `daemon start` spawns a detached permanent daemon and exits — there is no
# foreground mode — so neither supervisor can track the real process. That
# shapes both branches below: launchd gets RunAtLoad with no KeepAlive, and
# systemd gets Type=oneshot + RemainAfterExit with no Restart=. A restart
# directive on a command that always exits 0 would just re-run it in a tight
# loop. If the daemon ever dies, any CBM client (OpenCode, Claude Code, the
# CLI) starts it again on demand.
{ lib, pkgs, ... }:

{
  home.packages = [ pkgs.codebase-memory-mcp ];

  # `codebase-memory-mcp install` correctly detects the nix-managed binary and
  # leaves PATH alone — then hardcodes ~/.local/bin/codebase-memory-mcp into
  # every config it writes anyway (Claude Code hooks + mcp entry, the cbm-*
  # hook scripts, opencode's mcp entry and plugin), so all of them ENOENT. The
  # hooks use exec form (`args`), so there is no shell and no PATH lookup to
  # fall back on.
  #
  # Making that one path exist fixes every consumer at once and — unlike
  # patching the generated files — survives re-running `install` / `update`.
  home.file.".local/bin/codebase-memory-mcp".source = lib.getExe pkgs.codebase-memory-mcp;

  launchd.agents.cbm-lens = lib.mkIf pkgs.stdenv.hostPlatform.isDarwin {
    enable = true;
    config = {
      ProgramArguments = [
        "${pkgs.codebase-memory-mcp}/bin/codebase-memory-mcp"
        "daemon"
        "start"
      ];
      RunAtLoad = true;
    };
  };

  # WantedBy default.target, not graphical-session.target: this is a
  # session-independent dev daemon, and cork is headless. ExecStop is explicit
  # because systemd has no handle on the detached process to kill.
  systemd.user.services.cbm-lens = lib.mkIf pkgs.stdenv.hostPlatform.isLinux {
    Unit.Description = "codebase-memory-mcp coordination daemon (CBM Lens)";
    Service = {
      Type = "oneshot";
      RemainAfterExit = true;
      ExecStart = "${lib.getExe pkgs.codebase-memory-mcp} daemon start";
      ExecStop = "${lib.getExe pkgs.codebase-memory-mcp} daemon stop";
    };
    Install.WantedBy = [ "default.target" ];
  };
}

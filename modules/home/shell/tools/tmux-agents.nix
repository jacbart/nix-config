# Wire AI agents (Claude Code, OpenCode) into tmux-agent-indicator so tmux
# shows running / needs-input / done per pane and tmux-agent-notify pings the
# desktop (visual options + notifier live in tmux.nix).
{
  pkgs,
  lib,
  ...
}:
let
  pluginDir = "${pkgs.tmux-agent-indicator}/share/tmux-plugins/agent-indicator";

  # Stable path: upstream hook JSON + OpenCode plugin both default to it.
  stateCmd =
    state:
    "\"$HOME/.tmux/plugins/tmux-agent-indicator/scripts/agent-state.sh\" --agent claude --state ${state} >/dev/null 2>&1 || true";

  hook = matcher: state: {
    inherit matcher;
    hooks = [
      {
        type = "command";
        command = stateCmd state;
      }
    ];
  };

  claudeHooks = builtins.toJSON {
    UserPromptSubmit = [ (hook "" "running") ];
    PermissionRequest = [ (hook "" "needs-input") ];
    PreToolUse = [ (hook "AskUserQuestion" "needs-input") ];
    PostToolUse = [ (hook "AskUserQuestion" "running") ];
    Stop = [ (hook "" "done") ];
  };

  # ~/.claude/settings.json is mutable and shared with herdr / rex / cbm, so
  # merge instead of owning it: drop any prior tmux-agent-indicator entries,
  # then append ours. Idempotent across rebuilds.
  mergeClaudeHooks = pkgs.writeShellApplication {
    name = "merge-claude-agent-indicator-hooks";
    runtimeInputs = [
      pkgs.jq
      pkgs.coreutils
    ];
    text = ''
      settings="$HOME/.claude/settings.json"
      [ -f "$settings" ] || exit 0
      tmp=$(mktemp "$settings.XXXXXX")
      jq --argjson ours '${claudeHooks}' '
        .hooks = (
          (.hooks // {})
          | with_entries(.value |= map(select(
              ([.hooks[]?.command // ""] | any(contains("tmux-agent-indicator"))) | not
            )))
          | with_entries(select(.value | length > 0))
        )
        | reduce ($ours | to_entries[]) as $e (.; .hooks[$e.key] = ((.hooks[$e.key] // []) + $e.value))
      ' "$settings" > "$tmp"
      if cmp -s "$tmp" "$settings"; then
        rm -f "$tmp"
      else
        mv "$tmp" "$settings"
      fi
    '';
  };
in
{
  home.file = {
    ".tmux/plugins/tmux-agent-indicator".source = pluginDir;
    ".config/opencode/plugins/tmux-agent-indicator.js".source =
      "${pluginDir}/plugins/opencode-tmux-agent-indicator.js";
  };

  home.activation.claudeAgentIndicatorHooks = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    run ${lib.getExe mergeClaudeHooks}
  '';
}

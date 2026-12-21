{
  pkgs,
  lib,
  hostname,
  inputs,
  ...
}:
let
  # Per-host gruvbox variant (egel/tmux-gruvbox): dark | dark256 | light | light256
  hostGruvbox =
    {
      boojum = "dark256";
      cork = "dark";
      ash = "light256";
      unicron = "light";
      sycamore = "dark256";
      oak = "dark";
      mesquite = "light256";
      maple = "light";
      iso = "dark256";
    }
    .${hostname} or "dark256";

  # Distinct tmux colours (palette 0–255) for borders / current window — add new hosts here.
  hostAccent =
    {
      boojum = "colour33";
      cork = "colour166";
      ash = "colour76";
      unicron = "colour45";
      sycamore = "colour135";
      oak = "colour208";
      mesquite = "colour61";
      maple = "colour9";
      iso = "colour12";
    }
    .${hostname} or "colour33";

  gitu = (
    pkgs.unstable.gitu.overrideAttrs (old: {
      doCheck = false;
    })
  );

  # Pin plugins in the Nix closure (no TPM / no prefix+I). Same upstreams as nixpkgs tmuxPlugins.
  tmuxPlugins = pkgs.tmuxPlugins;

  sesh = pkgs.unstable.sesh;
  # Same derivation as ff-nav.nix: one package, two binaries.
  ff = inputs.ff.packages.${pkgs.stdenv.hostPlatform.system}.default;

  # PATH for fzf-tmux reload hooks + tmux kill-session (see https://github.com/joshmedeski/sesh)
  seshFzf = pkgs.writeShellScript "tmux-sesh-fzf" ''
    export PATH="${
      lib.makeBinPath [
        sesh
        pkgs.fzf
        pkgs.fd
        pkgs.tmux
      ]
    }:$PATH"
    sesh connect "$(sesh list --icons | fzf-tmux -p 80%,70% \
      --no-sort --ansi --border-label ' sesh ' --prompt 'all> ' \
      --header '  ^a all ^t tmux ^g configs ^x zoxide ^d tmux kill ^f find' \
      --bind 'tab:down,btab:up' \
      --bind 'ctrl-a:change-prompt(all> )+reload(sesh list --icons)' \
      --bind 'ctrl-t:change-prompt(tmux> )+reload(sesh list -t --icons)' \
      --bind 'ctrl-g:change-prompt(config> )+reload(sesh list -c --icons)' \
      --bind 'ctrl-x:change-prompt(zoxide> )+reload(sesh list -z --icons)' \
      --bind 'ctrl-f:change-prompt(find> )+reload(fd -H -d 2 -t d -E .Trash . ~)' \
      --bind 'ctrl-d:execute(tmux kill-session -t {2..})+change-prompt(all> )+reload(sesh list --icons)' \
      --preview-window 'right:55%' \
      --preview 'sesh preview {}')"
  '';

  # sesh window picker (https://github.com/joshmedeski/sesh — tmux + ff).
  # fzf-tmux made its own popup; ff has no --tmux, so the geometry moved to the
  # display-popup binding below. --fullscreen because the popup already owns its
  # window, so an inline box would float in empty space (same as prefix+C-f).
  seshWindowFf = pkgs.writeShellScript "tmux-sesh-window-ff" ''
    export PATH="${
      lib.makeBinPath [
        sesh
        ff
      ]
    }:$PATH"
    choice=$(sesh window | ff --fullscreen --prompt 'window> ') || exit 0
    exec sesh window "$choice"
  '';

  # tmux-agent-indicator notification-command: desktop ping when an agent needs
  # input / finishes. Plugin passes AGENT_NAME/AGENT_STATE/AGENT_SESSION/AGENT_WINDOW;
  # TMUX_PANE is inherited from the agent's hook process. Darwin banners are
  # clickable (focus Ghostty + jump tmux to the pane); Linux gets notify-send.
  tmuxAgentNotify = pkgs.writeShellApplication {
    name = "tmux-agent-notify";
    runtimeInputs = [
      pkgs.tmux
    ]
    ++ (if pkgs.stdenv.hostPlatform.isDarwin then [ pkgs.terminal-notifier ] else [ pkgs.libnotify ]);
    text = ''
      pane="''${TMUX_PANE:-}"
      agent="''${AGENT_NAME:-agent}"
      state="''${AGENT_STATE:-}"
      where="''${AGENT_SESSION:-?}:''${AGENT_WINDOW:-?}"

      # Already looking at it (active pane of the active window of an attached session)? Stay quiet.
      if [ -n "$pane" ]; then
        visible=$(tmux display-message -p -t "$pane" \
          '#{&&:#{session_attached},#{&&:#{window_active},#{pane_active}}}' 2>/dev/null || echo 0)
        [ "$visible" = "1" ] && exit 0
      fi

      case "$state" in
        needs-input) title="🤖 $agent needs input" ;;
        done) title="✅ $agent done" ;;
        *) title="$agent: $state" ;;
      esac

      ${
        if pkgs.stdenv.hostPlatform.isDarwin then
          ''
            args=(-title "$title" -message "$where" -sound Glass -activate com.mitchellh.ghostty)
            if [ -n "$pane" ]; then
              tmuxbin=$(command -v tmux)
              args+=(-group "tmux-agent-$pane"
                -execute "$tmuxbin switch-client -t '$pane' \\; select-window -t '$pane' \\; select-pane -t '$pane'")
            fi
            terminal-notifier "''${args[@]}" >/dev/null 2>&1 || true
          ''
        else
          ''
            notify-send -a tmux "$title" "$where" || true
          ''
      }
    '';
  };

  # prefix+a: jump to the pane an agent is waiting on (needs-input first, then done).
  tmuxAgentJump = pkgs.writeShellApplication {
    name = "tmux-agent-jump";
    runtimeInputs = [
      pkgs.tmux
      pkgs.gnugrep
      pkgs.gnused
    ];
    text = ''
      env=$(tmux show-environment -g 2>/dev/null | grep -E '^TMUX_AGENT_PANE_.*_STATE=' || true)
      target=""
      for want in "needs-input" "done"; do
        target=$(printf '%s\n' "$env" | grep -E "_STATE=$want\$" \
          | sed -E 's/^TMUX_AGENT_PANE_(.*)_STATE=.*/\1/' | while read -r p; do
            tmux display-message -p -t "$p" '#{pane_id}' >/dev/null 2>&1 && { echo "$p"; break; }
          done)
        [ -n "$target" ] && break
      done
      if [ -z "$target" ]; then
        tmux display-message "no agent waiting"
        exit 0
      fi
      tmux switch-client -t "$target" \; select-window -t "$target" \; select-pane -t "$target"
    '';
  };

  # sesh connect --root from active pane cwd (replaces default prefix+9 = select-window -t 9)
  seshRoot = pkgs.writeShellScript "tmux-sesh-root" ''
    export PATH="${lib.makeBinPath [ sesh ]}:$PATH"
    pane=$(tmux display-message -p '#{pane_current_path}' 2>/dev/null) || exit 1
    cd "$pane" || exit 1
    exec sesh connect --root "$(pwd)"
  '';
in
{
  home = {
    # Install tmux
    packages = [
      pkgs.tmux
      sesh
      gitu # TUI Git client inspired by Magit
    ];

    # sesh — https://github.com/joshmedeski/sesh (starter only; force=false keeps your local edits on switch)
    file.".config/sesh/sesh.toml" = {
      force = false;
      text = ''
        #:schema https://github.com/joshmedeski/sesh/raw/main/sesh.schema.json

        # sesh reads this from $XDG_CONFIG_HOME/sesh/sesh.toml (here: ~/.config/sesh/sesh.toml).

        # Hide sessions from pickers / lists.
        blacklist = []

        # How many trailing path segments to use for auto session names (default 1).
        # dir_length = 2

        # Order of session types in lists: tmux, config, tmuxinator, zoxide.
        # sort_order = [ "tmux", "config", "tmuxinator", "zoxide" ]

        # Example fixed session (uncomment and edit):
        # [[session]]
        # name = "dotfiles"
        # path = "~/workspace/personal/nix-config"

        # Example pattern for many repos (uncomment and edit):
        # [[wildcard]]
        # pattern = "~/workspace/*"
        # startup_command = "nvim"

        # Default preview in pickers (paths from Nix store at generation time).
        [default_session]
        preview_command = "${pkgs.eza}/bin/eza --all --git --icons --color=always {}"
      '';
    };

    # Tmux home dir config file
    file.".tmux.conf".text = ''
      # 50ms (not 10): Ghostty sends multi-byte kitty sequences (e.g. CSI 27 u
      # for Esc). Below macOS timer granularity tmux can split them into a bare
      # ESC + fragments — apps then insert ^[ as text instead of aborting and
      # every bottom-input becomes a trap. 50ms keeps Esc snappy.
      set -sg escape-time 50

      # Plugins (from nixpkgs; no TPM — avoids translucent/odd status from mixed load order + @plugin)
      run '${tmuxPlugins.sensible}/share/tmux-plugins/sensible/sensible.tmux'
      set -g @tmux-gruvbox '${hostGruvbox}'
      set -g @tmux-gruvbox-statusbar-alpha 'false'
      # place the agent indicator in gruvbox's rightmost (hostname) status slot
      set -g @tmux-gruvbox-right-status-z '#{agent_session_dots} #h #{agent_indicator}'
      run '${tmuxPlugins.gruvbox}/share/tmux-plugins/gruvbox/gruvbox-tpm.tmux'
      run '${tmuxPlugins.better-mouse-mode}/share/tmux-plugins/better-mouse-mode/scroll_copy_mode.tmux'

      # tmux-agent-indicator: AI agent state in pane borders / window titles / status bar.
      # Agents report state via hooks (see tmux-agents.nix); options must precede the run line.
      set -g @agent-indicator-icons 'claude=🤖,opencode=💻,default=🤖'
      set -g @agent-indicator-reset-on-focus 'on'
      set -g @agent-indicator-animation-enabled 'on'
      set -g @agent-indicator-needs-input-border 'colour214'
      set -g @agent-indicator-needs-input-window-title-bg 'colour214'
      set -g @agent-indicator-needs-input-window-title-fg 'black'
      set -g @agent-indicator-done-border 'colour142'
      set -g @agent-indicator-done-window-title-bg 'colour142'
      set -g @agent-indicator-done-window-title-fg 'black'
      set -g @agent-indicator-notification-states 'needs-input,done'
      set -g @agent-indicator-notification-command '${tmuxAgentNotify}/bin/tmux-agent-notify'
      set -g @agent-indicator-session-dots-attention-color 'colour214'
      unbind a
      bind-key a run-shell '${tmuxAgentJump}/bin/tmux-agent-jump'
      run '${pkgs.tmux-agent-indicator}/share/tmux-plugins/agent-indicator/agent-indicator.tmux'

      # Window Splitting
      unbind %
      bind | split-window -h -f -c '#{pane_current_path}'
      bind \\ split-window -h -c '#{pane_current_path}'
      bind _ split-window -v -f -c '#{pane_current_path}'
      bind - split-window -v -c '#{pane_current_path}'

      # Must be tmux-* or screen-* (tmux(1)): xterm-* inside tmux breaks UTF-8, ACS, prompts (eza/starship/etc.).
      set-option -g default-terminal "tmux-256color"
      set-option -sa terminal-overrides ",xterm*:Tc,ghostty:Tc"
      set-option -g allow-passthrough on
      set-option -g mouse on
      # Let apps (aerc :copy-link, hx, ssh'd tools) set the system clipboard
      # via OSC 52; the default `external` silently drops it.
      set-option -g set-clipboard on
      # Forward OSC 8 hyperlinks to Ghostty so links in aerc/less are clickable.
      set-option -sa terminal-features ",xterm*:hyperlinks"

      # Kitty keyboard protocol (Ghostty <-> tmux <-> crossterm/ratatui apps):
      # without this tmux mangles the capability handshake and apps mis-decode
      # or swallow keys (everything echoes at the bottom). Negotiated per-app,
      # so legacy apps (hx, fzf) just keep legacy keys.
      set-option -s extended-keys on
      set-option -sa terminal-features ",xterm*:extkeys"

      # sesh (https://github.com/joshmedeski/sesh): pairs with prefix+L (sesh last); no quit on last session close
      set -g detach-on-destroy off
      bind-key x kill-pane

      set-option -g status-keys vi
      set-window-option -g mode-keys vi

      # Don't exit copy mode when mouse drags
      unbind -T copy-mode-vi MouseDragEnd1Pane
      bind-key -T copy-mode-vi Escape send-keys -X cancel

      # scroll speed
      unbind -T copy-mode-vi WheelUpPane
      unbind -T copy-mode-vi WheelDownPane
      bind-key -T copy-mode-vi WheelUpPane send-keys -X scroll-up
      bind-key -T copy-mode-vi WheelDownPane send-keys -X scroll-down

      # Pane titles
      unbind t
      bind-key t setw pane-border-status
      set-option -g pane-border-format "#{pane_title}"

      # Rename pane
      unbind T
      bind-key T command-prompt -p "(rename-pane)" -I "#T" "select-pane -T '%%'"

      # remote session
      unbind C-r
      bind-key C-r command-prompt "new-session -s %1 ssh %1 \; set-option default-command \"ssh %1\""

      # sesh: zoxide-backed session manager (needs zoxide in shell — programs.zoxide)
      unbind s
      bind-key K display-popup -h 90% -w 50% -E "${sesh}/bin/sesh picker -i"
      bind-key s run-shell "${seshFzf}"
      bind-key L run-shell "${sesh}/bin/sesh last"
      bind-key W display-popup -w 60% -h 50% -E "${seshWindowFf}"
      unbind 9
      bind-key 9 run-shell "${seshRoot}"

      # tmux 3.8 defaults popups to its own grey theme colours; use the
      # terminal's background/foreground like a normal pane.
      set -g popup-style default
      set -g popup-border-style default

      # Journal
      unbind j
      bind-key j display-popup -y 55% -h 75% -E "hx ~/workspace/journal/"

      # Simple shell popup
      unbind e
      bind-key e display-popup -y 55% -h 75% -E "$SHELL"

      # gitu popup
      unbind g
      bind-key g display-popup -y 55% -h 75% -d '#{pane_current_path}' -E "gitu"

      # ff-nav on the old broot keys: f in this pane, F in a new one. Both go
      # through the zsh widget rather than running ff-nav directly, for the
      # reason spelled out under source-file below -- "cd here" needs a shell.
      unbind f
      bind-key f send-keys C-f

      unbind F
      bind-key F new-window -c '#{pane_current_path}' \; send-keys C-f

      # ff-nav: fuzzy navigate + open ($EDITOR / execute / system opener). The
      # binding ships with ff now (shell/ff.tmux, installed to $out/share/ff),
      # so run it rather than keep a second copy here to drift. It forwards
      # prefix+C-f as a bare C-f so zsh's own widget (ff-nav.nix) handles it --
      # that shell is what "cd here" has to reach, and a popup has none, so it
      # would end up typing `cd <dir>` into the pane instead. The cost is that a
      # forwarded C-f reaches whatever is running when the pane is not at a
      # shell prompt. The file also carries commented popup and pane-navigation
      # alternatives; this config wants neither. It also binds prefix+C-n to a
      # browse-only notes popup (ff-nav on $NOTES_DIR, set in ff-nav.nix);
      # creating a note from typed text is the zsh widget's C-n.
      #
      # source-file, not run: the plugin `run` lines above execute *shell
      # scripts* that call back into tmux, while this is a tmux config file.
      # `run` on it silently binds nothing.
      source-file '${ff}/share/ff/ff.tmux'

      # Scooter popup
      bind-key S display-popup -y 55% -h 75% -d '#{pane_current_path}' -E "scooter"

      # Aerc popup
      unbind m
      bind-key m display-popup -y 55% -h 55% -w 75% -E "aerc"

      is_hx="ps -o state= -o comm= -t '#{pane_tty}' \
        | grep -iqE '^[^TXZ ]+ +(\\S+\\/)?g?(view|l?n?hx?x?|fzf|ff)(diff)?$'"
      bind-key -n 'C-h' if-shell "$is_hx" 'send-keys C-h'  'select-pane -L'
      bind-key -n 'C-j' if-shell "$is_hx" 'send-keys C-j'  'select-pane -D'
      bind-key -n 'C-k' if-shell "$is_hx" 'send-keys C-k'  'select-pane -U'
      bind-key -n 'C-l' if-shell "$is_hx" 'send-keys C-l'  'select-pane -R'

      # Per-host cue: active pane border only (leave status line to gruvbox — avoids clashing colours)
      set -g pane-active-border-style 'fg=${hostAccent},bold'
    '';
  };
}

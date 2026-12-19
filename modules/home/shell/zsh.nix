{
  config,
  pkgs,
  lib,
  inputs,
  ...
}:
let
  system = pkgs.stdenv.hostPlatform.system;
  ff = inputs.ff.packages.${system}.default;
  rest = inputs.rest.packages.${system}.default;
  jaws = inputs.jaws.packages.${system}.default;
  deploy-rs = inputs.deploy-rs.packages.${system}.default;
  inherit (pkgs.stdenv.hostPlatform) isLinux isDarwin;

  sesh = pkgs.unstable.sesh;
  seshZshCompletion = pkgs.runCommand "sesh-zsh-completion" { } ''
    ${sesh}/bin/sesh completion zsh > $out
  '';
in
{
  imports = [ ./tools/starship.nix ];

  home = {
    file.".zsh/completions/_sesh".source = seshZshCompletion;
    sessionPath = [
      "$HOME/.local/bin"
      "$HOME/go/bin"
      "$HOME/.cargo/bin"
    ]
    ++ lib.optional isDarwin "/opt/homebrew/bin";
    packages =
      with pkgs;
      [
        dua # View disk space usage and delete unwanted data
        fswatch # A cross-platform file change monitor with multiple backends
        jaws # secrets manager cli
        # mdbook # markdown books
        # uv # python package/dep/runtime manager
        perl # Required for zplug
        htmlq # parser for html
        # Tracks unstable deliberately, but the system runs the stable channel's
        # older systemd (260.x), so nh has to tolerate a systemd-run without
        # `--output=cat`: nh 4.5.0 did not, 4.5.1+ falls back to `--pipe`.
        unstable.nh # nix helper cli
        rest # rest easy
        stu # TUI explorer application for Amazon S3
        # ff itself is installed by tools/ff-nav.nix, which the lite profile pulls
        # in without zsh.nix -- one derivation, both binaries, installed once.
        deploy-rs # multi-host nixos/darwin deploy tool
      ]
      ++ lib.optional isLinux unstable.tlrc;
  };

  programs.zsh = {
    enable = true;
    dotDir = config.home.homeDirectory;
    sessionVariables = {
      ZSHDATADIR = "${config.xdg.dataHome}/zsh";
    };
    shellAliases = {
      cd = "z";
      j = "z";
      ls = "eza";
      ll = "eza --long";
      la = "eza --long --all";
      tree = "eza --long --tree --level=3";
      cat = "bat --paging=never --style=plain";
      vc = "view_cert";
      oc = "opencode --agent plan .";
      hm = "home-manager";
      less = "bat --paging=always";
      lm = "if [ $(systemctl --user is-active lan-mouse) = \"inactive\" ]; then systemctl --user start lan-mouse && echo active; else systemctl --user stop lan-mouse && echo inactive; fi";
      more = "bat --paging=always";
      monitor = "fswatch -o . | while read; do clear; git diff; done";
      hist = "fc -RI";
      g = "gitu";
      gd = "git diff | delta";
      gdc = "git diff --cached | delta";
      gs = "git status";
      ga = "git add";
      gcm = "git commit -m";
      clock = "while :; do printf '\r%s ' \"$(date +%r)\"; sleep 1 ; done";
      nix-gc = lib.mkDefault "sudo nix-collect-garbage --delete-older-than 10d && nix-collect-garbage --delete-older-than 10d";
      rebuild-home = lib.mkDefault "nh home switch -b backup $HOME/workspace/personal/nix-config --ask";
      rebuild-host = lib.mkDefault (
        if isLinux then
          "nh os switch $HOME/workspace/personal/nix-config --ask"
        else if isDarwin then
          "nh darwin switch $HOME/workspace/personal/nix-config --ask"
        else
          ""
      );
    }
    // lib.optionalAttrs isLinux {
      secure = "ssh-add ~/.ssh/id_git";
    };
    shellGlobalAliases = {
      UUID = "$(uuidgen | tr -d \\n)";
      BUILD_UNICRON = "--builders 'unicron x86_64-linux'";
    };
    zplug = {
      enable = true;
      plugins = [
        { name = "multirious/zsh-helix-mode"; }
        {
          name = "plugins/git";
          tags = [ "from:oh-my-zsh" ];
        }
        { name = "zsh-users/zsh-autosuggestions"; }
        { name = "zsh-users/zsh-syntax-highlighting"; }
        { name = "zsh-users/zsh-completions"; }
        {
          name = "plugins/fzf";
          tags = [ "from:oh-my-zsh" ];
        }
      ];
    };
    history = {
      size = 500000;
      expireDuplicatesFirst = true;
      path = "${config.xdg.dataHome}/zsh/history";
    };
    setOptions = [
      "INC_APPEND_HISTORY"
      "HIST_IGNORE_DUPS"
      "HIST_IGNORE_SPACE"
    ];
    initContent = ''
      # Outside tmux, only fill in a sane TERM; never override tmux (-256color = correct terminfo inside panes).
      if [[ -z ''${TMUX:-} && ( -z ''${TERM:-} || ''${TERM} == dumb ) ]]; then
        export TERM=xterm-256color
      fi
    ''
    + ''
      fpath+=("$HOME/.zsh/completions")

      autoload -Uz edit-command-line
      zle -N edit-command-line
      bindkey -M hxins '^X' edit-command-line
      zstyle ':completion:*' matcher-list "" \
        'm:{a-z\-}={A-Z\_}' \
        'r:[^[:alpha:]]||[[:alpha:]]=** r:|=* m:{a-z\-}={A-Z\_}' \
        'r:|?=** m:{a-z\-}={A-Z\_}'
      zstyle ':completion:*' menu select
      ZSH_AUTOSUGGEST_CLEAR_WIDGETS+=(
        zhm_history_prev
        zhm_history_next
        zhm_prompt_accept
        zhm_accept
        zhm_accept_or_insert_newline
      )
      ZSH_AUTOSUGGEST_ACCEPT_WIDGETS+=(
        zhm_move_right
        zhm_clear_selection_move_right
      )
      ZSH_AUTOSUGGEST_PARTIAL_ACCEPT_WIDGETS+=(
        zhm_move_next_word_start
        zhm_move_next_word_end
      )
      ZSH_AUTOSUGGEST_HIGHLIGHT_STYLE="fg=#ff5f00"
      zhm-add-update-region-highlight-hook
      zhm_wrap_widget fzf-completion zhm_fzf_completion
      bindkey '^I' zhm_fzf_completion
      bindkey '^E' autosuggest-accept
      bindkey '^ ' forward-word

      # History search (C-r) on ff instead of fzf's own widget. Bound directly
      # rather than through zhm_wrap_widget, the same way ff-nav.nix binds C-f;
      # it has to land after fzf's key-bindings.zsh has claimed ^R, which is why
      # it lives here rather than in a separate mkAfter block.
      # fc -rln lists newest first; awk drops repeats, keeping the newest.
      # The box is drawn over the prompt row, so reset-prompt has to run on
      # every path out or the prompt stays erased. That rules out returning
      # early on ff's exit 130 -- a cancel leaves `selected` empty anyway, which
      # is the same "leave BUFFER alone" the exit code would have signalled.
      function ff-history-widget() {
        local selected
        selected=$(fc -rln 1 | awk '!seen[$0]++' | ${ff}/bin/ff --height-percentage 40 --prompt 'history> ')
        [[ -n $selected ]] && BUFFER=$selected && CURSOR=''${#BUFFER}
        zle reset-prompt
      }
      zle -N ff-history-widget
      bindkey -M emacs '^R' ff-history-widget
      bindkey -M viins '^R' ff-history-widget
      bindkey -M vicmd '^R' ff-history-widget
      bindkey -M hxins '^R' ff-history-widget

      # sesh (https://github.com/joshmedeski/sesh): pick tmux session outside tmux (Alt+s)
      function sesh-sessions() {
        {
          exec </dev/tty
          exec <&1
          local session
          session=$(${lib.getExe sesh} list -t -c | ${ff}/bin/ff --height-percentage 40 --prompt 'sesh> ')
          zle reset-prompt > /dev/null 2>&1 || true
          [[ -z "$session" ]] && return
          ${lib.getExe sesh} connect "$session"
        }
      }
      zle -N sesh-sessions
      bindkey -M emacs '\es' sesh-sessions
      bindkey -M vicmd '\es' sesh-sessions
      bindkey -M viins '\es' sesh-sessions
      bindkey -M hxins '\es' sesh-sessions
    '';
  };
}

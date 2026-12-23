# Taylor's home-manager config.
#
# Deliberately does NOT import home/shell — those profiles all pull in
# `shell/profiles/base.nix`, which is meep's fleet SSH config and keys. Taylor
# brings his own shell from github.com/taybart/dotfiles; nix supplies the
# binaries those dotfiles expect on $PATH, and nothing here writes a zsh config
# that would fight his.
{
  config,
  lib,
  pkgs,
  inputs,
  platform,
  ...
}:
let
  dotfiles = "${config.home.homeDirectory}/.dotfiles";
in
{
  imports = [ ./neovim.nix ];

  home.packages = with pkgs; [
    # his zshrc/path.zsh reach for these unconditionally
    starship
    ripgrep # also FZF_DEFAULT_COMMAND
    fzf

    # general cli
    curl
    fd
    gnumake42
    # Plain package, not programs.git: that would write ~/.config/git/config as
    # a second user-level config alongside his own ~/.gitconfig below.
    git
    jq
    unstable.yazi
    wget

    inputs.rest.packages.${platform}.default # taybart/rest
    midnight # taybart/midnight cli
  ];

  programs.home-manager.enable = true;

  home.sessionVariables = {
    EDITOR = "nvim";
    DOTFILES = dotfiles;
  };

  # His `./setup` symlinks these the same way; declaring them here means a plain
  # `home-manager switch` is enough and they survive a dotfiles re-clone.
  # Out-of-store so lazy.nvim can keep writing nvim/lazy-lock.json in place.
  #
  # .zshrc.local is his zshrc's own override hook (`sife $HOME/.zshrc.local`) —
  # the only seam where nix gets a word in, used here to pull in the generated
  # session vars that programs.zsh would normally have sourced for us.
  home.file = {
    ".config/nvim".source = config.lib.file.mkOutOfStoreSymlink "${dotfiles}/nvim";
    ".config/starship.toml".source =
      config.lib.file.mkOutOfStoreSymlink "${dotfiles}/shell/starship.toml";
    ".zshrc".source = config.lib.file.mkOutOfStoreSymlink "${dotfiles}/shell/zshrc";
    ".tmux.conf".source = config.lib.file.mkOutOfStoreSymlink "${dotfiles}/tmux.conf";
    # His `./setup` skips this one, but it is aliases and defaults only — the
    # identity lives in the ~/.gitconfig.local it includes, which stays unmanaged.
    ".gitconfig".source = config.lib.file.mkOutOfStoreSymlink "${dotfiles}/gitconfig";
    ".zshrc.local".text = ''
      . "$HOME/.nix-profile/etc/profile.d/hm-session-vars.sh"
    '';
  };

  # Bootstrap only: the symlinks above dangle on a fresh account until the repo
  # exists. Clones once, then never touches it again — taylor owns ~/.dotfiles.
  home.activation.cloneDotfiles = lib.hm.dag.entryBefore [ "writeBoundary" ] ''
    if [ ! -e "${dotfiles}" ]; then
      run ${lib.getExe pkgs.git} clone --recurse-submodules \
        https://github.com/taybart/dotfiles.git "${dotfiles}"
    fi
  '';
}

# Neovim for taylor — the editor is the point of this account.
#
# The config itself is NOT declared here: ~/.config/nvim is an out-of-store
# symlink into his dotfiles clone (see ./default.nix) and lazy.nvim keeps
# owning the plugin set and lazy-lock.json. Nix's job is the native side that
# lazy can't install on NixOS: language servers, formatters and toolchains.
# mason.nvim is in his plugin list but stays unused here — its prebuilt
# binaries are dynamically linked against paths that do not exist on NixOS.
{ pkgs, ... }:
{
  home.packages = with pkgs; [
    # His config leans on recent core APIs (vim.o.winborder, vim.lsp.enable,
    # vim.lsp.document_color) and his lockfile tracks plugins that assume the
    # same, so track unstable rather than the 26.11 channel's nvim.
    unstable.neovim

    # Language servers — the list in nvim/lua/lsp.lua, one package each.
    astro-language-server # astro
    clang-tools # clangd
    gopls # gopls
    vscode-langservers-extracted # html (also json/css/eslint)
    lua-language-server # lua_ls
    marksman # marksman
    ruff # ruff
    rust-analyzer # rust_analyzer
    typescript-language-server # ts_ls
    zls # zls

    # Formatters / codegen the config shells out to.
    stylua # nvim/stylua.toml
    gomodifytags # ftplugin/go.lua :AddTags / :RemoveTags
    uv # ftplugin/python.lua prefers `uv run` over bare python

    # Toolchains. go_1_27 explicitly: rest and midnight need it, and matching
    # the gopls build keeps export-data versions in sync.
    #
    # Rust comes from nixpkgs rather than rustup (which his other machines use)
    # for two reasons: rustup's `rust-analyzer` proxy collides with the real one
    # in buildEnv, and the proxy only resolves after a manual `rustup component
    # add` — the LSP has to work on first launch here. His path.zsh still puts
    # ~/.cargo/bin first, so a rustup he installs himself would take over.
    go_1_27
    cargo
    rustc
    clippy
    rustfmt
    nodejs
    python3

    # :TSUpdate compiles parsers from source — needs a C compiler and, for the
    # queries in nvim/queries, the tree-sitter CLI.
    gcc
    tree-sitter
  ];

  # kkharji/sqlite.lua (a dependency of his taybart plugins) dlopen()s
  # libsqlite3 by absolute path; without this it fails to load at startup.
  home.sessionVariables.LIBSQLITE = "${pkgs.sqlite.out}/lib/libsqlite3.so";
}

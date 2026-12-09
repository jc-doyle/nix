# Neovim (plugins managed by lazy.nvim in the config) and language servers from nixpkgs.
{ pkgs, link, ... }:
{
  home.packages = with pkgs; [
    neovim

    # plugin builds (telescope-fzf-native) and treesitter parsers
    gcc
    gnumake
    tree-sitter

    # language servers, enabled in dotfiles/nvim/lua/lsp/init.lua
    lua-language-server
    basedpyright
    ruff
    just-lsp
    emmet-language-server
    docker-compose-language-service
    dockerfile-language-server
    vscode-langservers-extracted # jsonls
    typescript # tsc --lsp (TypeScript 7 native server)
    svelte-language-server
    bash-language-server
    clang-tools # clangd
    gopls
    rust-analyzer
    nil
    nixfmt # used by nil for formatting

    # formatters (conform.nvim)
    biome
    prettierd
    prettier
  ];

  xdg.configFile."nvim".source = link "nvim";
}

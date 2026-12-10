# Shell, editor and toolchains. Projects pin their own versions in a flake devShell (loaded by direnv).
{ config, pkgs, link, ... }:
let
  # drop pure's blank line before each prompt
  pure = pkgs.pure-prompt.overrideAttrs {
    postPatch = "sed -i '/spacious/{n;s/print//}' pure.zsh";
  };
in
{
  home.packages = with pkgs; [
    fzf
    ripgrep
    fd

    gcc
    gnumake
    cmake
    pkg-config
    python3
    uv
    nodejs
    bun
    rustc
    cargo
    clippy
    rustfmt
    go

    neovim
    tree-sitter

    lua-language-server
    ty
    just-lsp
    emmet-language-server
    docker-compose-language-service
    dockerfile-language-server
    vscode-langservers-extracted
    typescript
    svelte-language-server
    bash-language-server
    shellcheck
    clang-tools
    gopls
    rust-analyzer
    nil
    nixfmt

    biome
    prettierd
    ruff
    shfmt
  ];

  home.sessionVariables = with config.xdg; {
    EDITOR = "nvim";
    CARGO_HOME = "${dataHome}/cargo";
    GOPATH = "${dataHome}/go";
    BUN_INSTALL = "${dataHome}/bun";
    NPM_CONFIG_USERCONFIG = "${configHome}/npm/npmrc";
    NODE_REPL_HISTORY = "${stateHome}/node_repl_history";
    PYTHON_HISTORY = "${stateHome}/python_history";
    PYTHONPYCACHEPREFIX = "${cacheHome}/python";
  };

  home.sessionPath = with config.xdg; [
    "$HOME/.local/bin"
    "${dataHome}/npm/bin"
    "${dataHome}/cargo/bin"
    "${dataHome}/go/bin"
    "${dataHome}/bun/bin"
  ];

  programs.direnv = {
    enable = true;
    nix-direnv.enable = true;
  };

  xdg.configFile = {
    "zsh".source = link "zsh";
    "nvim".source = link "nvim";
    "npm".source = link "npm";
  };

  xdg.dataFile = {
    "zsh/plugins/pure".source = "${pure}/share/zsh/site-functions";
    "zsh/plugins/zsh-vi-mode".source = "${pkgs.zsh-vi-mode}/share/zsh-vi-mode";
    "zsh/plugins/zsh-autosuggestions".source = "${pkgs.zsh-autosuggestions}/share/zsh-autosuggestions";
    "zsh/plugins/zsh-syntax-highlighting".source = "${pkgs.zsh-syntax-highlighting}/share/zsh-syntax-highlighting";
    "zsh/plugins/zsh-history-substring-search".source =
      "${pkgs.zsh-history-substring-search}/share/zsh-history-substring-search";
  };
}

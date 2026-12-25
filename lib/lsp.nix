# Every language server, keyed by its nvim-lspconfig name.
#   packages  installed for neovim; also on pi's PATH when `agent` is set
#   config    merged into neovim's lspconfig defaults; pi uses settings and init_options
#   agent     how pi starts the server and which files it handles
pkgs:
let
  inherit (pkgs) lib;

  servers = with pkgs; {
    tsc = {
      packages = [ typescript ];
      agent = {
        cmd = [
          "tsc"
          "--lsp"
          "--stdio"
        ];
        files = [
          ".ts"
          ".tsx"
          ".js"
          ".jsx"
          ".mjs"
          ".cjs"
          ".mts"
          ".cts"
        ];
        root_markers = [
          "tsconfig.json"
          "jsconfig.json"
          "package.json"
          ".git"
        ];
      };
    };

    ty = {
      packages = [ ty ];
      agent = {
        cmd = [
          "ty"
          "server"
        ];
        files = [
          ".py"
          ".pyi"
        ];
        root_markers = [
          "ty.toml"
          "pyproject.toml"
          "setup.py"
          "requirements.txt"
          ".git"
        ];
      };
    };

    gopls = {
      packages = [ gopls ];
      agent = {
        cmd = [ "gopls" ];
        files = [ ".go" ];
        root_markers = [
          "go.work"
          "go.mod"
          ".git"
        ];
      };
    };

    rust_analyzer = {
      packages = [ rust-analyzer ];
      agent = {
        cmd = [ "rust-analyzer" ];
        files = [ ".rs" ];
        root_markers = [ "Cargo.toml" ];
      };
    };

    nil_ls = {
      packages = [
        nil
        nixfmt
      ];
      config.settings.nil = {
        formatting.command = [ "nixfmt" ];
        nix.flake.autoArchive = true;
      };
      agent = {
        cmd = [ "nil" ];
        files = [ ".nix" ];
        root_markers = [
          "flake.nix"
          ".git"
        ];
      };
    };

    clangd = {
      packages = [ clang-tools ];
      agent = {
        cmd = [ "clangd" ];
        files = [
          ".c"
          ".h"
          ".cc"
          ".cpp"
          ".hpp"
        ];
        root_markers = [
          "compile_commands.json"
          ".clangd"
          ".git"
        ];
      };
    };

    bashls = {
      packages = [
        bash-language-server
        shellcheck
      ];
      agent = {
        cmd = [
          "bash-language-server"
          "start"
        ];
        files = [
          ".sh"
          ".bash"
        ];
        root_markers = [ ".git" ];
      };
    };

    lua_ls = {
      packages = [ lua-language-server ];
      agent = {
        cmd = [ "lua-language-server" ];
        files = [ ".lua" ];
        root_markers = [
          ".luarc.json"
          ".git"
        ];
      };
    };

    just = {
      packages = [ just-lsp ];
      agent = {
        cmd = [ "just-lsp" ];
        files = [
          "justfile"
          ".justfile"
          ".just"
        ];
        root_markers = [
          "justfile"
          ".git"
        ];
      };
    };

    docker_compose_language_service = {
      packages = [ docker-compose-language-service ];
      agent = {
        cmd = [
          "docker-compose-langserver"
          "--stdio"
        ];
        files = [
          "compose.yaml"
          "compose.yml"
          "docker-compose.yaml"
          "docker-compose.yml"
        ];
        root_markers = [ ];
      };
    };

    dockerls.packages = [ dockerfile-language-server ];
    jsonls.packages = [ vscode-langservers-extracted ];
    svelte.packages = [ svelte-language-server ];

    emmet_language_server = {
      packages = [ emmet-language-server ];
      config = {
        filetypes = [
          "astro"
          "css"
          "eruby"
          "html"
          "javascriptreact"
          "less"
          "sass"
          "scss"
          "typescriptreact"
          "vue"
        ];
        init_options.includeLanguages = {
          javascriptreact = "html";
          typescriptreact = "html";
        };
      };
    };
  };

  agentServers = lib.filterAttrs (_: s: s ? agent) servers;
in
{
  packages = lib.concatMap (s: s.packages) (lib.attrValues servers);
  agentPackages = lib.concatMap (s: s.packages) (lib.attrValues agentServers);
  json = pkgs.writeText "lsp-servers.json" (
    builtins.toJSON (lib.mapAttrs (_: s: removeAttrs s [ "packages" ]) servers)
  );
}

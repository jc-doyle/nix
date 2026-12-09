local SERVERS = {
  "lua_ls",
  "basedpyright",
  "ruff",
  "just",
  "emmet_language_server",
  "docker_compose_language_service",
  "dockerls",
  "jsonls",
  "tsc", -- TypeScript 7 native server (tsc --lsp); a project's node_modules tsc wins
  "svelte",
  "bashls",
  "clangd",
  "gopls",
  "rust_analyzer",
  "nil_ls",
}


local capabilities = vim.tbl_deep_extend("force",
  vim.lsp.protocol.make_client_capabilities(),
  require('cmp_nvim_lsp').default_capabilities()
)

local function load_server_config(server_name)
  local path = 'lsp.config.' .. server_name
  local ok, custom_config = pcall(require, path)
  if ok then
    return custom_config
  end
  return {}
end

local on_init = function(client)
  if client.server_capabilities then
    client.server_capabilities.semanticTokensProvider = false
  end
end

local server_config = {
  capabilities = vim.deepcopy(capabilities),
  on_init = on_init,
}
vim.lsp.config('*', server_config)

-- on_attach doesn't merge in the config chain (server-defined ones win), so map keys on LspAttach
vim.api.nvim_create_autocmd('LspAttach', {
  callback = function(args)
    require('mappings.lsp').set(vim.lsp.get_client_by_id(args.data.client_id))
  end,
})

local setup_servers = function(servers)
  for _, server_name in ipairs(servers) do
    local custom_config = load_server_config(server_name)
    vim.lsp.config(server_name, custom_config)
    vim.lsp.enable(server_name)
  end
end

-- Servers come from nixpkgs (modules/home/editor.nix), not Mason.
setup_servers(SERVERS)

-- Servers and their shared settings come from lib/lsp.nix; lspconfig supplies cmd and root detection.
-- lsp/config/<name>.lua holds neovim-only overrides.
local servers_file = vim.fs.joinpath(vim.env.XDG_CONFIG_HOME or vim.fn.expand("~/.config"), "lsp/servers.json")

local capabilities = vim.tbl_deep_extend("force",
  vim.lsp.protocol.make_client_capabilities(),
  require("cmp_nvim_lsp").default_capabilities()
)

vim.lsp.config("*", {
  capabilities = capabilities,
  on_init = function(client)
    client.server_capabilities.semanticTokensProvider = false
  end,
})

-- on_attach doesn't merge in the config chain (server-defined ones win), so map keys on LspAttach
vim.api.nvim_create_autocmd("LspAttach", {
  callback = function(args)
    require("mappings.lsp").set(vim.lsp.get_client_by_id(args.data.client_id))
  end,
})

local ok, servers = pcall(function()
  return vim.json.decode(table.concat(vim.fn.readfile(servers_file), "\n"))
end)
if not ok then
  vim.notify("lsp: cannot read " .. servers_file, vim.log.levels.WARN)
  return
end

for name, server in pairs(servers) do
  local has_override, override = pcall(require, "lsp.config." .. name)
  vim.lsp.config(name, vim.tbl_deep_extend("force", server.config or {}, has_override and override or {}))
  vim.lsp.enable(name)
end

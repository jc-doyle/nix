local web = { "biome", "prettierd", stop_after_first = true }

require("conform").setup({
  formatters_by_ft = {
    javascript = web,
    javascriptreact = web,
    typescript = web,
    typescriptreact = web,
    json = web,
    jsonc = web,
    css = web,
    python = { "ruff_format", "ruff_organize_imports" },
    sh = { "shfmt" },
  },
  default_format_opts = {
    lsp_format = "fallback",
  },
})

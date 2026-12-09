local actions = require('telescope.actions')
require("telescope").setup({
  defaults = {
    prompt_prefix = " 󰍉 ",
    selection_caret = " ",
    entry_prefix = " ",
    sorting_strategy = "ascending",
    layout_config = {
      horizontal = {
        prompt_position = "top",
        preview_width = 0.55,
      },
      width = 0.87,
      height = 0.80,
    },
    mappings = {
      i = {
        ['<C-j>'] = actions.move_selection_next,     -- down
        ['<C-k>'] = actions.move_selection_previous, -- up
        ['<C-u>'] = false,                           -- clear prompt instead of scrolling preview
        ['<C-d>'] = false,
      },
      n = {
        ["q"] = actions.close,
        ['<C-j>'] = actions.move_selection_next,
        ['<C-k>'] = actions.move_selection_previous,
      },
    },
  },

  extensions_list = { "themes", "terms" },
  extensions = {
    fzf = {
      fuzzy = true,                   -- false does exact matching only
      override_generic_sorter = true, -- override the generic sorter
      override_file_sorter = true,    -- override the file sorter
      case_mode = 'smart_case',       -- "ignore_case" | "respect_case" | "smart_case"
    },
  },
})
require("telescope").load_extension("fzf")

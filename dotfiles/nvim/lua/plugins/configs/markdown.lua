local config = {
  anti_conceal = {
    enabled = false
  },
  heading = {
    icons = { '▩ ', '▨ ', '□ ', '▪ ', '▫ ', '▫ '},
    sign = false,
    position = 'inline',
    below = "-",
    backgrounds = {}
  },
  paragraph = {
    left_margin = 1
  },
  bullet = {
    icons = { '∘', '⋅' },
  },
  code = {
    sign = false,
    highlight_language = 'RenderMarkdownCodeLanguage'
  },
  quote = {
    icon = '⣿'
  },
  indent = {
    enabled = true,
    skip_heading = true,
    icon = ''
  }
}


require('render-markdown').setup(config)



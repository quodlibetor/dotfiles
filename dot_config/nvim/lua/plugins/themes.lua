return {
  { "miikanissi/modus-themes.nvim", priority = 1000 },
  -- Loaded on demand by colors/grape.lua.
  { "nvim-mini/mini.base16", lazy = true },
  {
    "LazyVim/LazyVim",
    opts = {
      colorscheme = require("config.theme").colorscheme(),
    },
  },
}

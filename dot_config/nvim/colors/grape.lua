-- Grape: the wezterm dark_grape / light_grape palettes from
-- dot_config/wezterm/root_loops_themes.lua, applied as a base16 scheme.
-- Follows 'background'; keep the hex values in step with the wezterm file.
local palettes = {
  dark = {
    base00 = "#2b1a2f", -- background
    base01 = "#452c4a", -- ansi black: statusline, cursorline
    base02 = "#714b79", -- bright black: selection
    base03 = "#a67faf", -- comments (4.9:1)
    base04 = "#c385d1", -- cursor: line numbers, dark fg
    base05 = "#f3c0ff", -- foreground
    base06 = "#f0aeff",
    base07 = "#f9f0fb",
    base08 = "#e96e5d", -- red
    base09 = "#cfaa38", -- bright yellow
    base0A = "#b6952e", -- yellow
    base0B = "#4fb069", -- green
    base0C = "#32aabc", -- cyan
    base0D = "#7793ef", -- blue
    base0E = "#da62d2", -- magenta
    base0F = "#f38e7e", -- bright red
  },
  -- Accents are light_grape's, already darkened to clear the background.
  light = {
    base00 = "#f9f0fb", -- background
    base01 = "#f0daf5", -- ansi black: statusline, cursorline
    base02 = "#e6c4ee", -- selection
    base03 = "#8a6a92", -- comments (4.1:1)
    base04 = "#604765", -- cursor: line numbers, dark fg
    base05 = "#080509", -- foreground
    base06 = "#2a1d2d",
    base07 = "#080509",
    base08 = "#ae382b", -- red
    base09 = "#886c05", -- bright yellow
    base0A = "#775e01", -- yellow
    base0B = "#057132", -- green
    base0C = "#016c7a", -- cyan
    base0D = "#445bb2", -- blue
    base0E = "#a42c9e", -- magenta
    base0F = "#b15345", -- bright red
  },
}

require("mini.base16").setup({
  palette = palettes[vim.o.background == "light" and "light" or "dark"],
})
vim.g.colors_name = "grape"

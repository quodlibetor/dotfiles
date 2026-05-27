-- Picks the colorscheme for the current host and 'background'. spidroin gets
-- grape (colors/grape.lua) to match its wezterm panes; everywhere else, modus.
local M = {}

local is_spidroin = vim.uv.os_gethostname():match("^spidroin") ~= nil

function M.colorscheme()
  if is_spidroin then
    return "grape"
  end
  return vim.o.background == "light" and "modus_operandi" or "modus_vivendi"
end

return M

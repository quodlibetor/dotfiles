local wezterm = require("wezterm")
local act = wezterm.action
local root_loops_themes = require("root_loops_themes")

local function basename(s)
  local trimmed = string.gsub(s, "/+$", "")
  local cut = string.gsub(trimmed, "(.*/)(.*)", "%2")
  return cut
end

-- Function to check if a .git directory exists in the given path
--
-- This doesn't work  in remote directories, it's just a fallback if the precmd isn't working
local function has_git_dir(path)
  path = string.gsub(path, "/+$", "")
  local git_path = path .. "/.git"
  -- ugh... I think this is my only option until https://github.com/wez/wezterm/pull/4493 gets merged
  local cmd = "test -d '" .. git_path .. "' && echo 'exists' || echo 'not found'"
  local handle = io.popen(cmd)
  if handle ~= nil then
    local result = handle:read("*a")
    handle:close()
    return result:find("exists") ~= nil
  else
    wezterm.log_info("no handle")
  end
  return false
end

local git_root_cache = {}
-- walk up directories and check for .git directory
local function find_git_root(start_path)
  -- Check if the result is already cached
  if git_root_cache[start_path] ~= nil then
    return git_root_cache[start_path]
  end

  local path = start_path
  while path do
    if has_git_dir(path) then
      git_root_cache[start_path] = path
      return path
    end

    -- Strip the trailing component from the path
    local parent = path:match("(.*/)[^/]+/?$")
    if parent == path or parent == nil or parent == "" then
      git_root_cache[start_path] = ""
      return ""
    end
    path = parent:sub(1, -2) -- Remove trailing slash
  end
end

local function git_root_dir(tabinfo)
  local pane = tabinfo.active_pane
  local workdir = pane.current_working_dir or ""
  local gitroot = nil
  if pane.current_working_dir ~= nil then
    workdir = pane.current_working_dir.path
    workdir = basename(workdir)

    gitroot = pane.user_vars.git_root
    if gitroot == nil or gitroot == "" then
      gitroot = find_git_root(pane.current_working_dir.path)
    end
  end
  if gitroot ~= nil and gitroot ~= "" then
    gitroot = basename(gitroot)
    if gitroot ~= workdir then
      workdir = gitroot .. ".." .. workdir
    end
  end

  return workdir
end

wezterm.on("user-var-changed", function(window, pane, name, value)
  if name == "OPEN_URL" then
    wezterm.open_with(value)
  elseif name == "BWM_COPY_TEXT" then
    window:copy_to_clipboard(value, "Clipboard")
  end
end)

-- wezterm.gui is not available to the mux server, so take care to
-- do something reasonable when this config is evaluated by the mux
local function get_appearance()
  if wezterm.gui then
    return wezterm.gui.get_appearance()
  end
  return "Dark"
end

-- Each entry is { local_theme, coder_theme, spidroin_theme }: local panes get
-- the first, coder SSH panes the second, spidroin SSH panes the third, so
-- remote panes stay visually distinct.
-- The root_loops sets come from root_loops_themes.lua, registered as
-- config.color_schemes below; the builtin sets ship with wezterm.
-- Switch palettes by changing THEME_SET on the line below.
local THEME_SETS = {
  builtin = {
    dark = { "City Lights (Gogh)", "Modus-Vivendi-Tinted", "Catppuccin Mocha" },
    light = { "Silk Light (base16)", "zenwritten_light", "Catppuccin Latte" }, -- or 'Modus-Operandi-Tinted'
  },
  root_loops = {
    dark = { "dark_pineapple", "dark_blueberry", "dark_grape" },
    light = { "light_pineapple", "light_blueberry", "light_grape" },
  },
}
local THEME_SET = "root_loops"

local function scheme_for_appearance(appearance)
  local set = THEME_SETS[THEME_SET]
  local pair = appearance:find("Dark") and set.dark or set.light
  return pair[1], pair[2], pair[3]
end

local theme, coder_theme, spidroin_theme = scheme_for_appearance(get_appearance())

wezterm.on("window-focus-changed", function(window, pane)
  local conf = window:get_config_overrides() or {}
  local domain_name = pane:get_domain_name()
  if domain_name and domain_name:find("coder") then
    conf["color_scheme"] = coder_theme
  elseif domain_name and domain_name:find("spidroin") then
    conf["color_scheme"] = spidroin_theme
  else
    conf["color_scheme"] = nil
  end
  window:set_config_overrides(conf)
end)

local config = {}
if wezterm.config_builder then
  config = wezterm.config_builder()
end

-- Register the Root Loops schemes so they're resolvable by name below.
config.color_schemes = root_loops_themes

local tabline = wezterm.plugin.require("https://github.com/michaelbrusegard/tabline.wez")
local tabline_opts = {
  options = {
    icons_enabled = true,
    -- tabline auto-resolves builtin scheme names but not ones registered
    -- via config.color_schemes, so Root Loops themes have to be handed over
    -- as a table. Table themes need tabline >= v1.5; older clones reject
    -- them, which setup_tabline below recovers from.
    theme = root_loops_themes[theme] or theme,
    color_overrides = {},
    section_separators = {
      left = wezterm.nerdfonts.pl_left_hard_divider,
      right = wezterm.nerdfonts.pl_right_hard_divider,
    },
    component_separators = {
      left = wezterm.nerdfonts.pl_left_soft_divider,
      right = wezterm.nerdfonts.pl_right_soft_divider,
    },
    tab_separators = {
      left = wezterm.nerdfonts.pl_left_hard_divider,
      right = wezterm.nerdfonts.pl_right_hard_divider,
    },
  },
  sections = {
    tabline_a = { "hostname" },
    tabline_b = { "workspace" },
    tabline_c = { " " },
    tab_active = {
      { "zoomed", padding = 0 },
      "✨",
      "index",
      git_root_dir,
      " ✨",
    },
    tab_inactive = {
      "index",
      { "process", padding = { left = 0, right = 1 } },
      "-> ",
      git_root_dir,
    },
    tabline_x = {}, --'ram', 'cpu' },
    tabline_y = {}, --'datetime', 'battery' },
    tabline_z = { "hostname" },
  },
  extensions = {},
}

-- wezterm never auto-updates plugin clones, so any given host can be running a
-- tabline old enough to reject the theme table above. Left unguarded, that
-- error aborts the whole config and wezterm silently falls back to its built-in
-- defaults, dropping every setting below this point. Notably default_prog,
-- whose loss makes each pane a login shell that reprints the DevSpace banner.
local function setup_tabline()
  tabline.setup(tabline_opts)
  tabline.apply_to_config(config)
end

if not pcall(setup_tabline) then
  wezterm.log_error(
    "tabline rejected the theme table (plugin clone is likely stale); "
      .. "falling back to a builtin scheme. Fix with wezterm.plugin.update_all()."
  )
  tabline_opts.options.theme = "Catppuccin Mocha"
  if not pcall(setup_tabline) then
    wezterm.log_error("tabline setup failed entirely; continuing without a tabline.")
  end
end
config.font = wezterm.font("JetBrains Mono")

config.color_scheme = theme
-- Lighten or darken text that's too close to its background (WCAG ratio).
-- About 3 rather than the usual 4.5 so dim text (bright black: autosuggestions,
-- comments) can stay visibly fainter than normal text. The light themes'
-- colors are tuned to clear 3; 2.9 leaves margin for wezterm's contrast math
-- differing slightly from the tuning script's. See root_loops_themes.lua.
config.text_min_contrast_ratio = 2.9
-- Text under the cursor has no reason to be faint, so hold it to 4.5.
config.reverse_video_cursor_min_contrast = 4.5
config.use_ime = false
config.send_composed_key_when_right_alt_is_pressed = false
config.term = "wezterm"
config.default_prog = { "zsh" } -- don't launch as a login shell
-- Run panes in a local mux server so they survive the GUI crashing; the
-- GUI starts the server on first launch and reattaches on later ones.
config.unix_domains = { { name = "unix" } }
config.default_gui_startup_args = { "connect", "unix" }
config.ssh_domains = {
  {
    -- This name identifies the domain
    name = "coder.bwm",
    -- The hostname or address to connect to. Will be used to match settings
    -- from your ssh config file
    remote_address = "coder.bwm",
    -- The username to use on the remote host
    username = "coder",
  },
  {
    name = "coder.bwm-mega",
    remote_address = "coder.bwm-mega",
    -- The username to use on the remote host
    username = "coder",
  },
}
-- Per-host extra domains; only some hosts get this file (see .chezmoiignore).
local has_host_domains, host_domains = pcall(require, "host_ssh_domains")
if has_host_domains then
  for _, domain in ipairs(host_domains) do
    table.insert(config.ssh_domains, domain)
  end
elseif not tostring(host_domains):find("module 'host_ssh_domains' not found", 1, true) then
  wezterm.log_error("host_ssh_domains.lua failed to load: " .. tostring(host_domains))
end
config.keys = {
  {
    key = "r",
    mods = "CMD|SHIFT",
    action = wezterm.action.ReloadConfiguration,
  },
  -- These two also depend on the `send_compose_key..` setting above so that
  -- opt-b and opt-f mean forward/backward word instead of greek letters
  -- Make Option-Left equivalent to Alt-b which many line editors interpret as backward-word
  { key = "LeftArrow", mods = "OPT", action = wezterm.action({ SendString = "\x1bb" }) },
  -- Make Option-Right equivalent to Alt-f; forward-word
  { key = "RightArrow", mods = "OPT", action = wezterm.action({ SendString = "\x1bf" }) },
  -- On Linux, keyd turns Cmd-C/Cmd-V into Ctrl-Insert/Shift-Insert, which
  -- wezterm defaults to the primary selection; use the clipboard like
  -- every other app.
  { key = "Insert", mods = "CTRL",  action = act.CopyTo("Clipboard") },
  { key = "Insert", mods = "SHIFT", action = act.PasteFrom("Clipboard") },
  -- Cmd-Shift tab keys that work on both OSes. On Linux keyd sends Cmd as
  -- Ctrl, and plain Ctrl-T/W/N must reach the shell, so Cmd-Shift-T/W/N
  -- arrive as Ctrl-Shift-T/W/N, which are wezterm defaults. These add the
  -- same keys on macOS, and Cmd-Shift-[/] (a macOS default) on Linux.
  { key = "t", mods = "CMD|SHIFT",  action = act.SpawnTab("CurrentPaneDomain") },
  { key = "w", mods = "CMD|SHIFT",  action = act.CloseCurrentTab({ confirm = true }) },
  { key = "n", mods = "CMD|SHIFT",  action = act.SpawnWindow },
  { key = "[", mods = "CTRL|SHIFT", action = act.ActivateTabRelative(-1) },
  { key = "{", mods = "CTRL|SHIFT", action = act.ActivateTabRelative(-1) },
  { key = "]", mods = "CTRL|SHIFT", action = act.ActivateTabRelative(1) },
  { key = "}", mods = "CTRL|SHIFT", action = act.ActivateTabRelative(1) },
  {
    key = "-",
    mods = "CTRL",
    action = act.SplitVertical({ domain = "CurrentPaneDomain" }),
  },
  {
    key = "_",
    mods = "CTRL",
    action = act.SplitVertical({ domain = "CurrentPaneDomain" }),
  },
  {
    key = "%",
    mods = "CTRL",
    action = act.SplitHorizontal({ domain = "CurrentPaneDomain" }),
  },
  {
    key = "|",
    mods = "CTRL|SHIFT",
    action = act.SplitHorizontal({ domain = "CurrentPaneDomain" }),
  },
  {
    key = "\\", -- duplicate of | to reduce pinky strain
    mods = "CMD|CTRL",
    action = act.SplitHorizontal({ domain = "CurrentPaneDomain" }),
  },
  -- Clears the scrollback and viewport, and then sends CTRL-L to ask the
  -- shell to redraw its prompt
  {
    key = "k",
    mods = "CMD",
    action = act.Multiple({
      act.ClearScrollback("ScrollbackAndViewport"),
      act.SendKey({ key = "L", mods = "CTRL" }),
    }),
  },
}
-- On Linux keyd sends Cmd-1..9 as Alt-1..9 (browser tab switching), so
-- make them switch tabs here too, like Cmd-1..9 on macOS. Not on macOS,
-- where Option-digits type characters.
if wezterm.target_triple:find("linux") then
  for i = 1, 8 do
    table.insert(config.keys, { key = tostring(i), mods = "ALT", action = act.ActivateTab(i - 1) })
  end
  -- 9 is the last tab, matching wezterm's Cmd-9 default
  table.insert(config.keys, { key = "9", mods = "ALT", action = act.ActivateTab(-1) })
end
config.mouse_bindings = {
  {
    event = { Down = { streak = 3, button = "Left" } },
    action = wezterm.action.SelectTextAtMouseCursor("SemanticZone"),
    mods = "NONE",
  },
}

return config

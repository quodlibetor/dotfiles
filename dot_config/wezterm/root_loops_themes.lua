-- Root Loops color schemes (https://rootloops.sh)
-- Returned as a table keyed by scheme name so it can be plugged
-- straight into wezterm's `config.color_schemes`.
return {
  -- https://rootloops.sh?sugar=7&colors=8&sogginess=8&flavor=2&fruit=7&milk=1
  dark_blueberry = {
    foreground = "#8ae7f7",
    background = "#05262c",
    cursor_bg = "#36b3c6",
    cursor_border = "#6bdef1",
    cursor_fg = "#05262c",
    selection_bg = "#8ae7f7",
    selection_fg = "#05262c",
    ansi = {
      "#0c3e46",
      "#e96e5d",
      "#4fb069",
      "#b6952e",
      "#7793ef",
      "#da62d2",
      "#32aabc",
      "#36b3c6",
    },
    brights = {
      "#196772",
      "#f38e7e",
      "#5cc979",
      "#cfaa38",
      "#93abf4",
      "#e587dd",
      "#3fc1d6",
      "#6bdef1",
    },
  },
  -- https://rootloops.sh?sugar=7&colors=8&sogginess=8&flavor=2&fruit=3&milk=1
  dark_pineapple = {
    foreground = "#f4d274",
    background = "#2a2004",
    cursor_bg = "#bf9c31",
    cursor_border = "#edc658",
    cursor_fg = "#2a2004",
    selection_bg = "#f4d274",
    selection_fg = "#2a2004",
    ansi = {
      "#43350a",
      "#e96e5d",
      "#4fb069",
      "#b6952e",
      "#7793ef",
      "#da62d2",
      "#32aabc",
      "#bf9c31",
    },
    brights = {
      "#6e5917",
      "#f38e7e",
      "#5cc979",
      "#cfaa38",
      "#93abf4",
      "#e587dd",
      "#3fc1d6",
      "#edc658",
    },
  },
  -- https://rootloops.sh/?sugar=7&colors=6&sogginess=4&flavor=2&fruit=0&milk=0
  -- Accents darkened in OKLCH to 5.5:1 (normal) / 4.5:1 (bright), and bright
  -- black (dim text) to 3:1, against the background, so wezterm.lua's
  -- text_min_contrast_ratio leaves them alone.
  light_blueberry = {
    foreground = "#011519",
    background = "#baf3fe",
    cursor_bg = "#0d616d",
    cursor_border = "#033138",
    cursor_fg = "#baf3fe",
    selection_bg = "#011519",
    selection_fg = "#baf3fe",
    ansi = {
      "#87ebfc",
      "#a83226",
      "#056b30",
      "#715902",
      "#4056ac",
      "#9d2498",
      "#016673",
      "#0d616d",
    },
    brights = {
      "#0693a4",
      "#aa4d40",
      "#067a37",
      "#816605",
      "#5266a9",
      "#9f4799",
      "#007484",
      "#033138",
    },
  },
  -- https://rootloops.sh?sugar=7&colors=8&sogginess=5&flavor=2&fruit=3&milk=
  -- Accents darkened in OKLCH to 5.5:1 (normal) / 4.5:1 (bright), and bright
  -- black (dim text) to 3:1, against the background, so wezterm.lua's
  -- text_min_contrast_ratio leaves them alone.
  light_pineapple = {
    foreground = "#080602",
    background = "#f8f3e6",
    cursor_bg = "#5e502a",
    cursor_border = "#29220e",
    cursor_fg = "#f8f3e6",
    selection_bg = "#080602",
    selection_fg = "#f8f3e6",
    ansi = {
      "#eee2c2",
      "#af392c",
      "#057132",
      "#785f02",
      "#455cb3",
      "#a42c9e",
      "#016c7a",
      "#5e502a",
    },
    brights = {
      "#a18a4f",
      "#b15345",
      "#06813a",
      "#886c05",
      "#586cb0",
      "#a64da0",
      "#087b8a",
      "#29220e",
    },
  },
  -- pineapple with its base colors rotated to OKLCH hue 320 (purple); accents shared
  dark_grape = {
    foreground = "#f3c0ff",
    background = "#2b1a2f",
    cursor_bg = "#c385d1",
    cursor_border = "#f0aeff",
    cursor_fg = "#2b1a2f",
    selection_bg = "#f3c0ff",
    selection_fg = "#2b1a2f",
    ansi = {
      "#452c4a",
      "#e96e5d",
      "#4fb069",
      "#b6952e",
      "#7793ef",
      "#da62d2",
      "#32aabc",
      "#c385d1",
    },
    brights = {
      "#714b79",
      "#f38e7e",
      "#5cc979",
      "#cfaa38",
      "#93abf4",
      "#e587dd",
      "#3fc1d6",
      "#f0aeff",
    },
  },
  -- pineapple with its base colors rotated to OKLCH hue 320 (purple).
  -- Accents darkened in OKLCH to 5.5:1 (normal) / 4.5:1 (bright), and bright
  -- black (dim text) to 3:1, against the background, so wezterm.lua's
  -- text_min_contrast_ratio leaves them alone.
  light_grape = {
    foreground = "#080509",
    background = "#f9f0fb",
    cursor_bg = "#604765",
    cursor_border = "#2a1d2d",
    cursor_fg = "#f9f0fb",
    selection_bg = "#080509",
    selection_fg = "#f9f0fb",
    ansi = {
      "#f0daf5",
      "#ae382b",
      "#057132",
      "#775e01",
      "#445bb2",
      "#a42c9e",
      "#016c7a",
      "#604765",
    },
    brights = {
      "#a67faf",
      "#b15345",
      "#04803a",
      "#886c05",
      "#586cb0",
      "#a64da0",
      "#067a8a",
      "#2a1d2d",
    },
  },
}

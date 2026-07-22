---@class OhMyVimWizard
--- First-run wizard with 3 steps:
---   1. Experience Level (Beginner/Intermediate/Expert)
---   2. Primary Language (multi-select)
---   3. Theme Preference (with live preview)
--- Saves selections to state.lua and triggers plugin installation.
local notify = require("ohmyvim.utils.notify")
local path = require("ohmyvim.utils.path")

local M = {}

--- Wizard state for the current session.
---@type table
local _wizard_state = {
  experience = nil,   -- "beginner" | "intermediate" | "expert"
  languages = {},     -- { "typescript", "java", ... }
  theme = nil,        -- "tokyonight" | "catppuccin" | ...
}

--- Experience level options.
local experience_levels = {
  {
    id = "beginner",
    label = "Beginner",
    desc = "New to Neovim — I need guided defaults and simple keymaps",
    presets = { "web-dev" },
    options = {
      relativenumber = false,
      scrolloff = 5,
    },
  },
  {
    id = "intermediate",
    label = "Intermediate",
    desc = "Familiar with Neovim — I want productivity presets without bloat",
    presets = { "web-dev" },
    options = {
      relativenumber = true,
      scrolloff = 8,
    },
  },
  {
    id = "expert",
    label = "Expert",
    desc = "Power user — give me the tools, I'll configure the rest",
    presets = {},
    options = {},
  },
}

--- Language options (multi-select).
local languages = {
  { id = "typescript", label = "TypeScript / JavaScript", preset = "web-dev" },
  { id = "java",       label = "Java",                   preset = "java" },
  { id = "cpp",        label = "C / C++",                preset = "cpp" },
  { id = "dart",       label = "Dart (Flutter)",         preset = "mobile" },
  { id = "kotlin",     label = "Kotlin",                 preset = "mobile" },
}

--- Theme options for the wizard.
local theme_options = {
  { id = "tokyonight",  label = "Tokyo Night",   desc = "Dark, modern, popular" },
  { id = "catppuccin",  label = "Catppuccin",    desc = "Pastel, easy on the eyes" },
  { id = "gruvbox",     label = "Gruvbox",       desc = "Retro warm tones" },
  { id = "rose-pine",   label = "Rose Pine",     desc = "Muted, natural colors" },
  { id = "ohmyvim-dark", label = "oh-my-vim Dark", desc = "Built-in dark theme" },
}

--- ASCII art banner for the wizard.
local banner = {
  "",
  "  ╔══════════════════════════════════════╗",
  "  ║        oh-my-vim  First Run          ║",
  "  ║    Let's set up your environment     ║",
  "  ╚══════════════════════════════════════╝",
  "",
}

--- Render a selection menu in a floating window.
---@param title string
---@param items table[] Items with id, label, desc
---@param opts table Options: { multiselect = bool, selected = table }
---@return number|nil window id
---@return table|nil selected items
local function show_selection(title, items, opts)
  opts = opts or {}
  local selected = opts.selected or {}
  local selected_set = {}
  for _, s in ipairs(selected) do selected_set[s] = true end

  local lines = vim.deepcopy(banner)
  table.insert(lines, string.format("  Step: %s", title))
  table.insert(lines, "")

  for i, item in ipairs(items) do
    local marker = "  "
    if opts.multiselect then
      marker = selected_set[item.id] and "[x] " or "[ ] "
    else
      marker = tostring(i) .. ".  "
    end
    table.insert(lines, string.format("  %s%s", marker, item.label))
    if item.desc then
      table.insert(lines, string.format("       %s", item.desc))
    end
  end

  table.insert(lines, "")
  if opts.multiselect then
    table.insert(lines, "  <Space> Toggle selection  <CR> Confirm  <Esc> Cancel")
  else
    table.insert(lines, "  <CR> Select  <Esc> Cancel")
  end

  local bufnr = vim.api.nvim_create_buf(false, true)
  vim.api.nvim_buf_set_lines(bufnr, 0, -1, false, lines)
  vim.bo[bufnr].modifiable = false

  local width = 56
  local height = #lines
  local win = vim.api.nvim_open_win(bufnr, true, {
    relative = "editor",
    width = width,
    height = height,
    row = math.floor((vim.o.lines - height) / 2),
    col = math.floor((vim.o.columns - width) / 2),
    style = "minimal",
    border = "rounded",
    title = " " .. title .. " ",
    title_pos = "center",
  })

  return win, bufnr
end

--- Step 1: Experience Level selection.
---@param callback fun(level: table|nil)
local function step_experience(callback)
  local lines = vim.deepcopy(banner)
  table.insert(lines, "  Step 1/3: Experience Level")
  table.insert(lines, "")

  for i, level in ipairs(experience_levels) do
    table.insert(lines, string.format("  %d.  %s", i, level.label))
    table.insert(lines, string.format("      %s", level.desc))
  end

  table.insert(lines, "")
  table.insert(lines, "  <CR> Select  <Esc> Cancel")

  local bufnr = vim.api.nvim_create_buf(false, true)
  vim.api.nvim_buf_set_lines(bufnr, 0, -1, false, lines)
  vim.bo[bufnr].modifiable = false

  local width = 56
  local height = #lines
  local win = vim.api.nvim_open_win(bufnr, true, {
    relative = "editor",
    width = width,
    height = height,
    row = math.floor((vim.o.lines - height) / 2),
    col = math.floor((vim.o.columns - width) / 2),
    style = "minimal",
    border = "rounded",
    title = " oh-my-vim Setup ",
    title_pos = "center",
  })

  local choice_idx = 1

  local function render()
    local new_lines = vim.deepcopy(banner)
    table.insert(new_lines, "  Step 1/3: Experience Level")
    table.insert(new_lines, "")
    for i, level in ipairs(experience_levels) do
      local marker = i == choice_idx and "▸ " or "  "
      table.insert(new_lines, string.format("  %s%d.  %s", marker, i, level.label))
      table.insert(new_lines, string.format("      %s", level.desc))
    end
    table.insert(new_lines, "")
    table.insert(new_lines, "  <CR> Select  <Esc> Cancel  j/k Navigate")
    vim.api.nvim_buf_set_lines(bufnr, 0, -1, false, new_lines)
  end

  vim.keymap.set("n", "j", function()
    choice_idx = math.min(choice_idx + 1, #experience_levels)
    render()
  end, { buffer = bufnr, nowait = true })

  vim.keymap.set("n", "k", function()
    choice_idx = math.max(choice_idx - 1, 1)
    render()
  end, { buffer = bufnr, nowait = true })

  vim.keymap.set("n", "<CR>", function()
    vim.api.nvim_win_close(win, true)
    callback(experience_levels[choice_idx])
  end, { buffer = bufnr, nowait = true })

  vim.keymap.set("n", "<Esc>", function()
    vim.api.nvim_win_close(win, true)
    callback(nil)
  end, { buffer = bufnr, nowait = true })
end

--- Step 2: Language multi-select.
---@param callback fun(languages: string[])
local function step_languages(callback)
  local selected = {}

  local lines = vim.deepcopy(banner)
  table.insert(lines, "  Step 2/3: Primary Languages")
  table.insert(lines, "")

  for i, lang in ipairs(languages) do
    table.insert(lines, string.format("  [ ] %d.  %s", i, lang.label))
  end

  table.insert(lines, "")
  table.insert(lines, "  <Space> Toggle  <CR> Confirm  <Esc> Back")

  local bufnr = vim.api.nvim_create_buf(false, true)
  vim.api.nvim_buf_set_lines(bufnr, 0, -1, false, lines)
  vim.bo[bufnr].modifiable = false

  local width = 56
  local height = #lines
  local win = vim.api.nvim_open_win(bufnr, true, {
    relative = "editor",
    width = width,
    height = height,
    row = math.floor((vim.o.lines - height) / 2),
    col = math.floor((vim.o.columns - width) / 2),
    style = "minimal",
    border = "rounded",
    title = " oh-my-vim Setup ",
    title_pos = "center",
  })

  local selected_set = {}
  local cursor = 1

  local function render()
    local new_lines = vim.deepcopy(banner)
    table.insert(new_lines, "  Step 2/3: Primary Languages")
    table.insert(new_lines, "")
    for i, lang in ipairs(languages) do
      local checked = selected_set[lang.id] and "x" or " "
      local marker = i == cursor and "▸ " or "  "
      table.insert(new_lines, string.format("  %s[%s] %d.  %s", marker, checked, i, lang.label))
    end
    table.insert(new_lines, "")
    table.insert(new_lines, string.format("  Selected: %d  <Space> Toggle  <CR> Confirm  <Esc> Back", #selected))
    vim.api.nvim_buf_set_lines(bufnr, 0, -1, false, new_lines)
  end

  vim.keymap.set("n", "j", function()
    cursor = math.min(cursor + 1, #languages)
    render()
  end, { buffer = bufnr, nowait = true })

  vim.keymap.set("n", "k", function()
    cursor = math.max(cursor - 1, 1)
    render()
  end, { buffer = bufnr, nowait = true })

  vim.keymap.set("n", "<Space>", function()
    local lang_id = languages[cursor].id
    if selected_set[lang_id] then
      selected_set[lang_id] = nil
      -- Remove from selected list
      for i = #selected, 1, -1 do
        if selected[i] == lang_id then
          table.remove(selected, i)
          break
        end
      end
    else
      selected_set[lang_id] = true
      table.insert(selected, lang_id)
    end
    render()
  end, { buffer = bufnr, nowait = true })

  vim.keymap.set("n", "<CR>", function()
    vim.api.nvim_win_close(win, true)
    callback(selected)
  end, { buffer = bufnr, nowait = true })

  vim.keymap.set("n", "<Esc>", function()
    vim.api.nvim_win_close(win, true)
    callback(nil) -- Go back
  end, { buffer = bufnr, nowait = true })
end

--- Step 3: Theme selection with preview.
---@param callback fun(theme: string|nil)
local function step_theme(callback)
  local themes_mod = require("ohmyvim.themes")
  themes_mod.preview_start()

  local choice_idx = 1

  local function render(bufnr)
    local lines = vim.deepcopy(banner)
    table.insert(lines, "  Step 3/3: Theme Preference")
    table.insert(lines, "")

    for i, theme in ipairs(theme_options) do
      local marker = i == choice_idx and "▸ " or "  "
      table.insert(lines, string.format("  %s%d.  %s — %s", marker, i, theme.label, theme.desc))
    end

    table.insert(lines, "")
    table.insert(lines, "  j/k Navigate  <CR> Select  <Esc> Back  <Tab> Preview")
    vim.api.nvim_buf_set_lines(bufnr, 0, -1, false, lines)
  end

  local lines = vim.deepcopy(banner)
  table.insert(lines, "  Step 3/3: Theme Preference")
  table.insert(lines, "")
  for i, theme in ipairs(theme_options) do
    local marker = i == 1 and "▸ " or "  "
    table.insert(lines, string.format("  %s%d.  %s — %s", marker, i, theme.label, theme.desc))
  end
  table.insert(lines, "")
  table.insert(lines, "  j/k Navigate  <CR> Select  <Esc> Back  <Tab> Preview")

  local bufnr = vim.api.nvim_create_buf(false, true)
  vim.api.nvim_buf_set_lines(bufnr, 0, -1, false, lines)
  vim.bo[bufnr].modifiable = false

  local width = 56
  local height = #lines
  local win = vim.api.nvim_open_win(bufnr, true, {
    relative = "editor",
    width = width,
    height = height,
    row = math.floor((vim.o.lines - height) / 2),
    col = math.floor((vim.o.columns - width) / 2),
    style = "minimal",
    border = "rounded",
    title = " oh-my-vim Setup ",
    title_pos = "center",
  })

  -- Preview the first theme
  themes_mod.preview_apply(theme_options[1].id)

  vim.keymap.set("n", "j", function()
    choice_idx = math.min(choice_idx + 1, #theme_options)
    themes_mod.preview_apply(theme_options[choice_idx].id)
    render(bufnr)
  end, { buffer = bufnr, nowait = true })

  vim.keymap.set("n", "k", function()
    choice_idx = math.max(choice_idx - 1, 1)
    themes_mod.preview_apply(theme_options[choice_idx].id)
    render(bufnr)
  end, { buffer = bufnr, nowait = true })

  vim.keymap.set("n", "<Tab>", function()
    -- Explicitly preview current selection
    themes_mod.preview_apply(theme_options[choice_idx].id)
  end, { buffer = bufnr, nowait = true })

  vim.keymap.set("n", "<CR>", function()
    local theme = theme_options[choice_idx].id
    themes_mod.preview_stop()
    themes_mod.switch(theme)
    vim.api.nvim_win_close(win, true)
    callback(theme)
  end, { buffer = bufnr, nowait = true })

  vim.keymap.set("n", "<Esc>", function()
    themes_mod.preview_stop()
    vim.api.nvim_win_close(win, true)
    callback(nil) -- Go back
  end, { buffer = bufnr, nowait = true })
end

--- Apply wizard selections to config and state.
---@param experience table Experience level definition
---@param selected_languages string[] Selected language IDs
---@param theme string Theme name
local function apply_wizard_selections(experience, selected_languages, theme)
  local config = require("ohmyvim.config")
  local state = require("ohmyvim.config.state")
  local presets_mod = require("ohmyvim.presets")

  -- Collect presets from experience level + selected languages
  local presets_to_activate = {}
  local seen_presets = {}

  -- Add experience-level presets
  if experience.presets then
    for _, p in ipairs(experience.presets) do
      if not seen_presets[p] then
        table.insert(presets_to_activate, p)
        seen_presets[p] = true
      end
    end
  end

  -- Add language-specific presets
  for _, lang_id in ipairs(selected_languages) do
    for _, lang in ipairs(languages) do
      if lang.id == lang_id and lang.preset and not seen_presets[lang.preset] then
        table.insert(presets_to_activate, lang.preset)
        seen_presets[lang.preset] = true
      end
    end
  end

  -- Apply options from experience level
  local options = {}
  if experience.options then
    for k, v in pairs(experience.options) do
      options[k] = v
    end
  end

  -- Save to config
  config.update({
    theme = theme,
    presets = presets_to_activate,
    options = options,
  })

  -- Activate presets
  if #presets_to_activate > 0 then
    presets_mod.activate(presets_to_activate)
  end

  -- Mark setup complete
  state.mark_setup_complete()

  -- Show summary
  local summary = {
    "[oh-my-vim] Setup complete!",
    "",
    string.format("  Experience: %s", experience.label),
    string.format("  Languages:  %s", #selected_languages > 0 and table.concat(selected_languages, ", ") or "none"),
    string.format("  Theme:      %s", theme),
    string.format("  Presets:    %s", #presets_to_activate > 0 and table.concat(presets_to_activate, ", ") or "none"),
    "",
    "  Restart Neovim to apply all changes.",
  }

  notify.info(table.concat(summary, "\n"))
end

--- Run the full wizard (3 steps).
function M.run()
  -- Step 1: Experience Level
  step_experience(function(experience)
    if not experience then return end -- User cancelled

    _wizard_state.experience = experience

    -- Step 2: Languages
    step_languages(function(selected_languages)
      if selected_languages == nil then
        -- User pressed Esc — go back to step 1
        M.run()
        return
      end

      _wizard_state.languages = selected_languages

      -- Step 3: Theme
      step_theme(function(theme)
        if not theme then
          -- User pressed Esc — go back to step 2
          M.run()
          return
        end

        _wizard_state.theme = theme

        -- Apply all selections
        apply_wizard_selections(experience, selected_languages, theme)
      end)
    end)
  end)
end

--- Check if wizard should run automatically.
--- Returns true if this is the first run and setup is not complete.
---@return boolean should_run
function M.should_run()
  local state = require("ohmyvim.config.state")
  return state.is_first_run()
end

return M

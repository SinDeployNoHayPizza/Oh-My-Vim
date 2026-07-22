---@class OhMyVimThemePicker
--- Telescope-based theme browser with live preview.
--- Supports previewing themes on sample code, applying on select,
--- and restoring the original theme on cancel.
local notify = require("ohmyvim.utils.notify")

local M = {}

--- Sample code shown in the preview pane to demonstrate highlights.
local sample_code = {
  "-- Lua sample code for theme preview",
  "local M = {}",
  "",
  "--- A greeting function",
  "---@param name string",
  "---@return string",
  "function M.greet(name)",
  '  if name == nil then',
  '    return "Hello, World!"',
  "  end",
  "",
  '  local msg = string.format("Hello, %s!", name)',
  "  -- TODO: add i18n support",
  "  vim.notify(msg, vim.log.levels.INFO)",
  "  return msg",
  "end",
  "",
  "M.config = {",
  "  enabled = true,",
  "  count = 42,",
  '  path = "/tmp/test",',
  "  items = { \"alpha\", \"beta\", \"gamma\" },",
  "}",
  "",
  "return M",
}

--- Sample highlights that map to common Lua syntax groups.
--- Used to show how the theme colors different constructs.
local sample_highlights = {
  { group = "Comment",      text = "-- A comment line" },
  { group = "Keyword",      text = "function" },
  { group = "String",       text = '"Hello, World!"' },
  { group = "Number",       text = "42" },
  { group = "Boolean",      text = "true" },
  { group = "Function",     text = "M.greet(name)" },
  { group = "Variable",     text = "local msg" },
  { group = "Operator",     text = "==" },
  { group = "Type",         text = "@param" },
  { group = "Constant",     text = "M.config" },
  { group = "Identifier",   text = "vim.notify" },
  { group = "Statement",    text = "if name == nil then" },
}

--- Build the preview buffer content for a given theme.
---@param theme_name string
---@param current_theme string|nil
---@return string[] lines
local function build_preview_lines(theme_name, current_theme)
  local lines = {
    string.format("Theme: %s%s", theme_name,
      current_theme and theme_name == current_theme and " (current)" or ""),
    string.rep("─", 40),
    "",
  }

  -- Show highlight group samples
  for _, item in ipairs(sample_highlights) do
    local hl_exists, hl_def = pcall(vim.api.nvim_get_hl, 0, { name = item.group })
    local color_info = ""
    if hl_exists and hl_def then
      local fg = hl_def.fg and string.format("#%06x", hl_def.fg) or "none"
      local bg = hl_def.bg and string.format("#%06x", hl_def.bg) or "none"
      color_info = string.format(" (fg: %s)", fg)
    end
    table.insert(lines, string.format("  %-14s: %s%s", item.group, item.text, color_info))
  end

  table.insert(lines, "")
  table.insert(lines, string.rep("─", 40))
  table.insert(lines, "Preview — sample code:")

  -- Show sample code
  for _, code_line in ipairs(sample_code) do
    table.insert(lines, "  " .. code_line)
  end

  return lines
end

--- Open the theme picker with live preview.
function M.open()
  local ok, telescope = pcall(require, "telescope.pickers")
  if not ok then
    notify.error("Telescope not available")
    return
  end

  local finders = require("telescope.finders")
  local actions = require("telescope.actions")
  local action_state = require("telescope.actions.state")
  local conf = require("telescope.config").values
  local themes_mod = require("ohmyvim.themes")
  local config = require("ohmyvim.config")
  local state = require("ohmyvim.config.state")

  -- Save current theme for restoration on cancel
  local original_theme = themes_mod.current() or state.get_active_theme()

  -- Start live preview mode
  themes_mod.preview_start()

  -- Build picker entries
  local entries = themes_mod.list_for_picker()

  telescope.new({}, {
    prompt_title = "Themes",
    finder = finders.new_table({
      results = entries,
      entry_maker = function(entry)
        local current = themes_mod.current()
        local marker = (entry.name == current) and " ●" or ""
        return {
          value = entry,
          display = entry.display .. marker,
          ordinal = entry.name,
        }
      end,
    }),
    sorter = conf.generic_sorter({}),
    previewer = require("telescope.previewers").new_buffer_previewer({
      title = "Theme Preview",
      define_preview = function(self, entry)
        if not entry or not entry.value then return end
        local theme_name = entry.value.name
        local current = themes_mod.current()
        local lines = build_preview_lines(theme_name, current)
        vim.api.nvim_buf_set_lines(self.state.bufnr, 0, -1, false, lines)
        vim.bo[self.state.bufnr].filetype = "lua"
      end,
    }),
    attach_mappings = function(prompt_bufnr, map)
      -- Preview on selection change (move cursor up/down)
      local function preview_theme()
        local selection = action_state.get_selected_entry()
        if not selection or not selection.value then return end
        themes_mod.preview_apply(selection.value.name)
      end

      map("i", "<C-n>", function()
        actions.move_selection_next(prompt_bufnr)
        vim.schedule(preview_theme)
      end)
      map("i", "<C-p>", function()
        actions.move_selection_previous(prompt_bufnr)
        vim.schedule(preview_theme)
      end)
      map("n", "j", function()
        actions.move_selection_next(prompt_bufnr)
        vim.schedule(preview_theme)
      end)
      map("n", "k", function()
        actions.move_selection_previous(prompt_bufnr)
        vim.schedule(preview_theme)
      end)

      -- Also preview when cursor moves (for mouse clicks)
      map("n", "<2-LeftMouse>", function()
        actions.select_default(prompt_bufnr)
      end)
      map("i", "<2-LeftMouse>", function()
        actions.select_default(prompt_bufnr)
      end)

      -- Apply on Enter
      local function apply_theme()
        local selection = action_state.get_selected_entry()
        actions.close(prompt_bufnr)

        if not selection or not selection.value then
          themes_mod.preview_stop()
          return
        end

        local theme_name = selection.value.name
        themes_mod.switch(theme_name)
        notify.success(string.format("Theme applied: %s", theme_name))
      end

      map("i", "<CR>", apply_theme)
      map("n", "<CR>", apply_theme)

      -- Cancel with Esc — restore original theme
      local function cancel_preview()
        actions.close(prompt_bufnr)
        themes_mod.preview_stop()
        -- Restore the original theme
        if original_theme then
          themes_mod.switch(original_theme)
        end
      end

      map("i", "<Esc>", cancel_preview)
      map("n", "<Esc>", cancel_preview)
      map("n", "q", cancel_preview)

      return true
    end,
    layout_config = {
      width = 0.7,
      height = 0.7,
      prompt_position = "top",
    },
    sorting_strategy = "ascending",
  }):find()
end

return M

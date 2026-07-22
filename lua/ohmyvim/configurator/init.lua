---@class OhMyVimConfigurator
--- TUI Configurator entry point.
--- Provides the :OhMyVim command and top-level Telescope category picker.
--- Routes to sub-pickers: themes, plugins, presets, settings, export, help.
local notify = require("ohmyvim.utils.notify")

local M = {}

--- Lazy-loaded sub-modules (avoid circular deps at require time).
local _pickers = nil

local function ensure_pickers()
  if not _pickers then
    _pickers = {
      theme  = require("ohmyvim.configurator.theme-picker"),
      plugin = require("ohmyvim.configurator.plugin-picker"),
      preset = require("ohmyvim.configurator.preset-picker"),
      settings = require("ohmyvim.configurator.settings"),
      export = require("ohmyvim.configurator.export"),
    }
  end
  return _pickers
end

--- Category definitions for the top-level picker.
local categories = {
  { id = "theme",    label = "Themes",       icon = "  ", desc = "Browse and apply color themes" },
  { id = "plugin",   label = "Plugins",      icon = "  ", desc = "Enable, disable, or remove plugins" },
  { id = "preset",   label = "Presets",      icon = "  ", desc = "Activate language presets" },
  { id = "settings", label = "Settings",     icon = "⚙ ", desc = "Edit options, keymaps, and more" },
  { id = "export",   label = "Export/Import", icon = "  ", desc = "Backup, export, or import config" },
  { id = "help",     label = "Help",         icon = "❓", desc = "Keyboard shortcuts and documentation" },
}

--- Help text displayed when the user selects "Help".
local help_text = [[
oh-my-vim Configurator — Keyboard Shortcuts

  Theme Picker          Plugin Picker         Preset Picker
  ─────────────         ─────────────         ─────────────
  <CR>  Apply theme     <Space> Toggle on/off <Space> Toggle select
  <Esc> Cancel preview  <d>     Remove plugin <CR>   Activate
  <Tab> Preview theme   <q>     Close picker   <q>    Close picker

  Settings Editor       Export/Import         General
  ─────────────         ─────────────         ─────────
  <CR>  Edit value      <e>     Export config  <q>  Close picker
  <Esc> Cancel          <i>     Import config
  <Tab> Next field      <b>     Backup config

  Mouse: all pickers support mouse clicks on items and buttons.
]]

--- Open the top-level Telescope picker.
function M.open()
  local ok, telescope = pcall(require, "telescope.pickers")
  if not ok then
    notify.error("Telescope not available — install nvim-telescope/telescope.nvim")
    return
  end

  local finders = require("telescope.finders")
  local actions = require("telescope.actions")
  local action_state = require("telescope.actions.state")
  local conf = require("telescope.config").values

  -- Build preview content per category
  local function make_preview(cat)
    local lines = {
      cat.icon .. " " .. cat.label,
      "",
      cat.desc,
    }
    if cat.id == "help" then
      table.insert(lines, "")
      for line in help_text:gmatch("[^\n]+") do
        table.insert(lines, "  " .. line)
      end
    end
    return lines
  end

  telescope.new_entry_finder = telescope.new_entry_finder or finders.new_table

  telescope.new({}, {
    prompt_title = "oh-my-vim Configurator",
    finder = finders.new_table({
      results = categories,
      entry_maker = function(entry)
        return {
          value = entry,
          display = string.format("%s  %s", entry.icon, entry.label),
          ordinal = entry.label,
        }
      end,
    }),
    sorter = conf.generic_sorter({}),
    previewer = require("telescope.previewers").new_buffer_previewer({
      title = "Category Info",
      define_preview = function(self, entry)
        if not entry or not entry.value then return end
        local lines = make_preview(entry.value)
        vim.api.nvim_buf_set_lines(self.state.bufnr, 0, -1, false, lines)
        vim.bo[self.state.bufnr].filetype = "markdown"
      end,
    }),
    attach_mappings = function(prompt_bufnr, map)
      local function select_category()
        local selection = action_state.get_selected_entry()
        actions.close(prompt_bufnr)

        if not selection or not selection.value then
          return
        end

        local cat_id = selection.value.id
        local pickers = ensure_pickers()

        if cat_id == "theme" then
          pickers.theme.open()
        elseif cat_id == "plugin" then
          pickers.plugin.open()
        elseif cat_id == "preset" then
          pickers.preset.open()
        elseif cat_id == "settings" then
          pickers.settings.open()
        elseif cat_id == "export" then
          pickers.export.open()
        elseif cat_id == "help" then
          M.show_help()
        end
      end

      map("i", "<CR>", select_category)
      map("n", "<CR>", select_category)
      map("i", "<C-j>", function()
        actions.move_selection_next(prompt_bufnr)
      end)
      map("i", "<C-k>", function()
        actions.move_selection_previous(prompt_bufnr)
      end)

      -- Mouse support
      map("n", "<2-LeftMouse>", select_category)
      map("i", "<2-LeftMouse>", function()
        actions.select_default(prompt_bufnr)
      end)

      return true
    end,
    layout_config = {
      width = 0.5,
      height = 0.4,
      prompt_position = "top",
    },
    sorting_strategy = "ascending",
  }):find()
end

--- Display help text in a floating window.
function M.show_help()
  local lines = {}
  for line in help_text:gmatch("[^\n]+") do
    table.insert(lines, line)
  end

  local bufnr = vim.api.nvim_create_buf(false, true)
  vim.api.nvim_buf_set_lines(bufnr, 0, -1, false, lines)
  vim.bo[bufnr].modifiable = false
  vim.bo[bufnr].filetype = "markdown"

  local width = 60
  local height = #lines
  local win = vim.api.nvim_open_win(bufnr, true, {
    relative = "editor",
    width = width,
    height = height,
    row = math.floor((vim.o.lines - height) / 2),
    col = math.floor((vim.o.columns - width) / 2),
    style = "minimal",
    border = "rounded",
    title = " oh-my-vim Help ",
    title_pos = "center",
  })

  -- Close with q or Esc
  vim.keymap.set("n", "q", function()
    vim.api.nvim_win_close(win, true)
  end, { buffer = bufnr, nowait = true })
  vim.keymap.set("n", "<Esc>", function()
    vim.api.nvim_win_close(win, true)
  end, { buffer = bufnr, nowait = true })
end

--- Register the :OhMyVim command (replaces the stub in init.lua).
function M.register_command()
  vim.api.nvim_create_user_command("OhMyVim", function(opts)
    local args = vim.split(opts.args, "%s+")
    local subcmd = args[1]

    if subcmd == "" or subcmd == nil then
      M.open()
    elseif subcmd == "themes" or subcmd == "t" then
      ensure_pickers().theme.open()
    elseif subcmd == "plugins" or subcmd == "pl" then
      ensure_pickers().plugin.open()
    elseif subcmd == "presets" or subcmd == "p" then
      ensure_pickers().preset.open()
    elseif subcmd == "settings" or subcmd == "s" then
      ensure_pickers().settings.open()
    elseif subcmd == "export" or subcmd == "e" then
      ensure_pickers().export.open()
    elseif subcmd == "help" or subcmd == "h" then
      M.show_help()
    elseif subcmd == "version" or subcmd == "v" then
      local version = require("ohmyvim").version
      vim.notify(
        string.format("[oh-my-vim] Version %s", version),
        vim.log.levels.INFO
      )
    else
      vim.notify(
        string.format("[oh-my-vim] Unknown subcommand: %s (try :OhMyVim help)", subcmd),
        vim.log.levels.WARN
      )
    end
  end, {
    nargs = "*",
    complete = function()
      return { "themes", "plugins", "presets", "settings", "export", "help", "version" }
    end,
    desc = "oh-my-vim TUI configurator",
  })
end

return M

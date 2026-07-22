---@class OhMyVimPresetPicker
--- Preset activation UI via Telescope.
--- Shows available presets with descriptions, composability info,
--- and multi-select support.
local notify = require("ohmyvim.utils.notify")

local M = {}

--- Build preset entries with active status and composability info.
---@return table[] entries
local function build_preset_entries()
  local presets_mod = require("ohmyvim.presets")
  local active = presets_mod.get_active()
  local active_set = {}
  for _, name in ipairs(active) do
    active_set[name] = true
  end

  local all_names = presets_mod.list()
  local entries = {}

  for _, name in ipairs(all_names) do
    local def = presets_mod.get(name)
    local is_active = active_set[name] or false

    local marker = is_active and "●" or "○"
    local display = string.format("%s  %-20s", marker, name)
    if def and def.description then
      display = display .. "  " .. def.description
    end

    table.insert(entries, {
      name = name,
      active = is_active,
      definition = def,
      display = display,
      value = name,
    })
  end

  return entries
end

--- Build composability info lines for a preset.
---@param preset table Preset definition
---@return string[] lines
local function build_composability_lines(preset)
  local lines = {}

  if preset.languages then
    table.insert(lines, "Languages: " .. table.concat(preset.languages, ", "))
  end

  if preset.plugins and #preset.plugins > 0 then
    table.insert(lines, string.format("Plugins (%d):", #preset.plugins))
    for _, plugin in ipairs(preset.plugins) do
      table.insert(lines, "  + " .. plugin)
    end
  end

  if preset.treesitter and #preset.treesitter > 0 then
    table.insert(lines, string.format("Treesitter (%d):", #preset.treesitter))
    for _, parser in ipairs(preset.treesitter) do
      table.insert(lines, "  + " .. parser)
    end
  end

  if preset.formatters and #preset.formatters > 0 then
    table.insert(lines, "Formatters: " .. table.concat(preset.formatters, ", "))
  end

  if preset.linters and #preset.linters > 0 then
    table.insert(lines, "Linters: " .. table.concat(preset.linters, ", "))
  end

  if preset.keymaps and #preset.keymaps > 0 then
    table.insert(lines, string.format("Keymaps (%d):", #preset.keymaps))
    for _, km in ipairs(preset.keymaps) do
      local mode = km[1] or ""
      local lhs = km[2] or ""
      table.insert(lines, string.format("  %s %s", mode, lhs))
    end
  end

  return lines
end

--- Open the preset picker with multi-select.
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
  local presets_mod = require("ohmyvim.presets")
  local config = require("ohmyvim.config")

  -- Track multi-select toggles
  local toggled = {}
  local entries = build_preset_entries()

  -- Initialize toggled state from current active presets
  for _, entry in ipairs(entries) do
    toggled[entry.name] = entry.active
  end

  local function make_display(entry)
    local is_on = toggled[entry.name]
    local marker = is_on and "●" or "○"
    local desc = entry.definition and entry.definition.description or ""
    return string.format("%s  %-20s  %s", marker, entry.name, desc)
  end

  telescope.new({}, {
    prompt_title = "Presets",
    finder = finders.new_table({
      results = entries,
      entry_maker = function(entry)
        return {
          value = entry,
          display = make_display(entry),
          ordinal = entry.name,
        }
      end,
    }),
    sorter = conf.generic_sorter({}),
    previewer = require("telescope.previewers").new_buffer_previewer({
      title = "Preset Info",
      define_preview = function(self, entry)
        if not entry or not entry.value then return end
        local preset_name = entry.value.name
        local def = entry.value.definition
        local is_on = toggled[preset_name]

        local lines = {
          string.format("Preset: %s %s", preset_name, is_on and "(active)" or ""),
          "",
        }

        if def then
          if def.description then
            table.insert(lines, def.description)
            table.insert(lines, "")
          end
          local composability = build_composability_lines(def)
          for _, line in ipairs(composability) do
            table.insert(lines, line)
          end
        end

        table.insert(lines, "")
        table.insert(lines, string.rep("─", 40))
        table.insert(lines, "Actions:")
        table.insert(lines, "  <Space> — Toggle select")
        table.insert(lines, "  <CR>    — Activate/deactivate selected")
        table.insert(lines, "  <Esc>   — Close")

        vim.api.nvim_buf_set_lines(self.state.bufnr, 0, -1, false, lines)
        vim.bo[self.state.bufnr].filetype = "markdown"
      end,
    }),
    attach_mappings = function(prompt_bufnr, map)
      -- Toggle selection (multi-select)
      local function toggle_selection()
        local selection = action_state.get_selected_entry()
        if not selection or not selection.value then return end

        local name = selection.value.name
        toggled[name] = not toggled[name]

        -- Update display
        local picker = action_state.get_current_picker(prompt_bufnr)
        if picker and picker.refresh then
          picker:refresh()
        end

        local status = toggled[name] and "selected" or "deselected"
        notify.info(string.format("%s: %s", name, status))
      end

      map("i", "<Space>", toggle_selection)
      map("n", "<Space>", toggle_selection)

      -- Apply all toggled presets
      local function apply_presets()
        actions.close(prompt_bufnr)

        local to_activate = {}
        local to_deactivate = {}
        local active_before = presets_mod.get_active()

        -- Figure out what changed
        for name, is_on in pairs(toggled) do
          local was_active = false
          for _, a in ipairs(active_before) do
            if a == name then was_active = true break end
          end

          if is_on and not was_active then
            table.insert(to_activate, name)
          elseif not is_on and was_active then
            table.insert(to_deactivate, name)
          end
        end

        -- Deactivate first
        for _, name in ipairs(to_deactivate) do
          presets_mod.deactivate(name)
        end

        -- Then activate new ones
        if #to_activate > 0 then
          presets_mod.activate(to_activate)
          -- Save to config
          config.update({ presets = presets_mod.get_active() })
          notify.success(
            string.format("Presets updated: %s activated, %s deactivated",
              table.concat(to_activate, ", "),
              #to_deactivate > 0 and table.concat(to_deactivate, ", ") or "none"
            )
          )
        else
          notify.info("No preset changes")
        end
      end

      map("i", "<CR>", apply_presets)
      map("n", "<CR>", apply_presets)

      -- Close without changes
      local function close_picker()
        actions.close(prompt_bufnr)
      end

      map("i", "<Esc>", close_picker)
      map("n", "q", close_picker)

      -- Mouse support
      map("n", "<2-LeftMouse>", function()
        actions.select_default(prompt_bufnr)
      end)
      map("i", "<2-LeftMouse>", function()
        actions.select_default(prompt_bufnr)
      end)

      return true
    end,
    layout_config = {
      width = 0.6,
      height = 0.5,
      prompt_position = "top",
    },
    sorting_strategy = "ascending",
  }):find()
end

return M

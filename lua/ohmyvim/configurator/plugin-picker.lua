---@class OhMyVimPluginPicker
--- Plugin enable/disable/remove UI via Telescope.
--- Shows installed plugins with status indicators and supports toggling.
local notify = require("ohmyvim.utils.notify")

local M = {}

--- Status icons for plugin states.
local icons = {
  loaded  = "●",
  stopped = "○",
  lazy    = "◉",
  removed = "✗",
}

--- Build plugin entries from lazy.nvim.
---@return table[] entries
local function build_plugin_entries()
  local ok, lazy = pcall(require, "lazy")
  if not ok then
    return {}
  end

  local plugins = lazy.plugins()
  local entries = {}

  for _, plugin in ipairs(plugins) do
    local status
    if plugin._.loaded then
      status = icons.loaded
    elseif plugin.lazy then
      status = icons.lazy
    else
      status = icons.stopped
    end

    local display = string.format("%s  %-30s", status, plugin.name)
    if plugin.desc then
      display = display .. "  " .. plugin.desc
    end

    table.insert(entries, {
      name = plugin.name,
      loaded = plugin._.loaded,
      lazy = plugin.lazy or false,
      display = display,
      value = plugin,
    })
  end

  return entries
end

--- Open the plugin picker.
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

  local entries = build_plugin_entries()

  telescope.new({}, {
    prompt_title = "Plugins",
    finder = finders.new_table({
      results = entries,
      entry_maker = function(entry)
        return {
          value = entry,
          display = entry.display,
          ordinal = entry.name,
        }
      end,
    }),
    sorter = conf.generic_sorter({}),
    previewer = require("telescope.previewers").new_buffer_previewer({
      title = "Plugin Info",
      define_preview = function(self, entry)
        if not entry or not entry.value then return end
        local p = entry.value
        local lines = {
          "Plugin: " .. p.name,
          string.rep("─", 40),
          "",
          "Status: " .. (p.loaded and "Loaded" or p.lazy and "Lazy-loaded" or "Not loaded"),
          "Lazy:   " .. (p.lazy and "yes" or "no"),
          "",
        }

        if p.value then
          local info = p.value
          if info.url then
            table.insert(lines, "URL: " .. info.url)
          end
          if info.dir then
            table.insert(lines, "Dir: " .. info.dir)
          end
          if info.dependencies then
            table.insert(lines, "")
            table.insert(lines, "Dependencies:")
            for _, dep in ipairs(info.dependencies) do
              local dep_name = type(dep) == "string" and dep or dep[1] or "unknown"
              table.insert(lines, "  - " .. dep_name)
            end
          end
        end

        table.insert(lines, "")
        table.insert(lines, string.rep("─", 40))
        table.insert(lines, "Actions:")
        table.insert(lines, "  <CR>  — Toggle enable/disable")
        table.insert(lines, "  <d>   — Remove plugin")
        table.insert(lines, "  <Esc> — Close")

        vim.api.nvim_buf_set_lines(self.state.bufnr, 0, -1, false, lines)
        vim.bo[self.state.bufnr].filetype = "markdown"
      end,
    }),
    attach_mappings = function(prompt_bufnr, map)
      -- Toggle plugin enable/disable
      local function toggle_plugin()
        local selection = action_state.get_selected_entry()
        if not selection or not selection.value then return end

        local plugin_name = selection.value.name
        local ok, lazy = pcall(require, "lazy")
        if not ok then
          notify.error("lazy.nvim not available")
          return
        end

        if selection.value.loaded then
          -- Disable: stop the plugin
          pcall(function()
            lazy.loader(plugin_name)
            local plugin = require("lazy.core.config").plugins[plugin_name]
            if plugin then
              vim.cmd("Lazy disable " .. plugin_name)
            end
          end)
          notify.info(string.format("Disabled plugin: %s", plugin_name))
        else
          -- Enable: load the plugin
          pcall(function()
            vim.cmd("Lazy enable " .. plugin_name)
            lazy.loader(plugin_name)
          end)
          notify.info(string.format("Enabled plugin: %s", plugin_name))
        end

        -- Refresh the picker
        actions.close(prompt_bufnr)
        M.open()
      end

      map("i", "<CR>", toggle_plugin)
      map("n", "<CR>", toggle_plugin)

      -- Remove plugin
      local function remove_plugin()
        local selection = action_state.get_selected_entry()
        if not selection or not selection.value then return end

        local plugin_name = selection.value.name
        actions.close(prompt_bufnr)

        vim.ui.input({
          prompt = string.format("Remove plugin '%s'? (y/N): ", plugin_name),
        }, function(input)
          if input and input:lower() == "y" then
            pcall(function()
              vim.cmd("Lazy clean")
            end)
            notify.info(string.format("Plugin removal queued: %s", plugin_name))
          end
        end)
      end

      map("n", "d", remove_plugin)
      map("n", "<2-LeftMouse>", function()
        actions.select_default(prompt_bufnr)
      end)
      map("i", "<2-LeftMouse>", function()
        actions.select_default(prompt_bufnr)
      end)

      -- Close
      map("i", "<Esc>", function()
        actions.close(prompt_bufnr)
      end)
      map("n", "q", function()
        actions.close(prompt_bufnr)
      end)

      return true
    end,
    layout_config = {
      width = 0.7,
      height = 0.6,
      prompt_position = "top",
    },
    sorting_strategy = "ascending",
  }):find()
end

return M

---@class OhMyVimExport
--- Export/Import config, backup/restore functionality.
--- Provides export as Lua file, import with diff view, and backup/restore.
local notify = require("ohmyvim.utils.notify")
local path = require("ohmyvim.utils.path")

local M = {}

--- Ensure export/backup directories exist.
local function ensure_dirs()
  path.ensure_dir(path.export_dir())
  path.ensure_dir(path.backup_dir())
end

--- Get timestamped filename.
---@param prefix string
---@param ext string
---@return string filename
local function timestamped_name(prefix, ext)
  return string.format("%s_%s.%s", prefix, os.date("%Y%m%d_%H%M%S"), ext)
end

--- Export current config to a Lua file.
---@return string|nil filepath The exported file path, or nil on failure
function M.export_config()
  ensure_dirs()

  local config = require("ohmyvim.config")
  local cfg = config.get()

  local export_path = path.join(path.export_dir(), timestamped_name("config", "lua"))

  -- Build export content
  local lines = {
    "-- oh-my-vim exported configuration",
    string.format("-- Exported: %s", os.date("%Y-%m-%dT%H:%M:%S")),
    string.format("-- Schema version: %d", cfg.version or 1),
    "",
    "local M = {}",
    "",
  }

  -- Serialize each field
  local field_order = { "version", "theme", "presets", "options", "keymaps", "lsp", "formatters" }
  for _, field in ipairs(field_order) do
    local value = cfg[field]
    if value ~= nil then
      table.insert(lines, string.format("M.%s = %s", field, config.serialize(value)))
      table.insert(lines, "")
    end
  end

  table.insert(lines, "return M")

  local ok, err = pcall(vim.fn.writefile, lines, export_path)
  if not ok then
    notify.error(string.format("Export failed: %s", err))
    return nil
  end

  notify.success(string.format("Config exported to: %s", export_path))
  return export_path
end

--- Create a backup of current config.
---@return string|nil filepath Backup file path, or nil on failure
function M.backup_config()
  ensure_dirs()

  local config_path = path.config_file()
  if not path.exists(config_path) then
    notify.warn("No config file to backup")
    return nil
  end

  local backup_path = path.join(path.backup_dir(), timestamped_name("config", "lua"))

  local ok, err = pcall(function()
    local content = vim.fn.readfile(config_path)
    vim.fn.writefile(content, backup_path)
  end)

  if not ok then
    notify.error(string.format("Backup failed: %s", err))
    return nil
  end

  notify.success(string.format("Config backed up to: %s", backup_path))
  return backup_path
end

--- List available backups.
---@return table[] backups List of { path, name, time }
function M.list_backups()
  ensure_dirs()
  local backups = {}
  local backup_path = path.backup_dir()

  if not path.exists(backup_path) then
    return backups
  end

  local ok, iter = pcall(vim.fs.dir, backup_path)
  if not ok then
    return backups
  end

  for fname, ftype in iter do
    if ftype == "file" and fname:match("%.lua$") then
      local full_path = path.join(backup_path, fname)
      local stat = vim.loop.fs_stat(full_path)
      table.insert(backups, {
        path = full_path,
        name = fname,
        time = stat and stat.mtime.sec or 0,
      })
    end
  end

  -- Sort by time descending (newest first)
  table.sort(backups, function(a, b) return a.time > b.time end)
  return backups
end

--- Restore config from a backup file.
---@param backup_path string Path to the backup file
---@return boolean success
function M.restore_config(backup_path)
  if not path.exists(backup_path) then
    notify.error(string.format("Backup not found: %s", backup_path))
    return false
  end

  local config_path = path.config_file()

  -- Backup current before restoring
  M.backup_config()

  local ok, err = pcall(function()
    local content = vim.fn.readfile(backup_path)
    vim.fn.writefile(content, config_path)
  end)

  if not ok then
    notify.error(string.format("Restore failed: %s", err))
    return false
  end

  notify.success("Config restored — restart Neovim to apply")
  return true
end

--- Show a diff between current config and an imported file.
---@param import_path string Path to the file to compare
function M.show_diff(import_path)
  if not path.exists(import_path) then
    notify.error(string.format("File not found: %s", import_path))
    return
  end

  local config_path = path.config_file()
  local current_exists = path.exists(config_path)

  if not current_exists then
    notify.info("No current config — import will be applied directly")
    return
  end

  -- Open diff view
  vim.cmd("diffsplit " .. import_path)
end

--- Import config from a file with diff preview.
---@param import_path string|nil Path to import (nil = prompt user)
function M.import_config(import_path)
  if not import_path then
    -- Prompt for file path
    vim.ui.input({
      prompt = "Import config file path: ",
      completion = "file",
    }, function(input)
      if input and input ~= "" then
        M.import_config(input)
      end
    end)
    return
  end

  if not path.exists(import_path) then
    notify.error(string.format("File not found: %s", import_path))
    return
  end

  -- Validate the imported config
  local ok, imported = pcall(dofile, import_path)
  if not ok or type(imported) ~= "table" then
    notify.error("Invalid config file — must return a Lua table")
    return
  end

  local config = require("ohmyvim.config")
  local valid, errors = config.validate(imported)
  if not valid then
    notify.error("Config validation failed:\n" .. table.concat(errors, "\n"))
    return
  end

  -- Backup before import
  M.backup_config()

  -- Show diff if current config exists
  local config_path = path.config_file()
  if path.exists(config_path) then
    notify.info("Showing diff — save and close to apply import")
    M.show_diff(import_path)
    return
  end

  -- Direct import if no current config
  local content = vim.fn.readfile(import_path)
  local write_ok, write_err = pcall(vim.fn.writefile, content, config_path)
  if not write_ok then
    notify.error(string.format("Import failed: %s", write_err))
    return
  end

  notify.success("Config imported — restart Neovim to apply")
end

--- Open the export/import picker.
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

  local actions_list = {
    { id = "export",  label = "Export Config",    icon = "  ", desc = "Export current config to a Lua file" },
    { id = "import",  label = "Import Config",    icon = "  ", desc = "Import config with diff preview" },
    { id = "backup",  label = "Backup Config",    icon = "  ", desc = "Create a timestamped backup" },
    { id = "restore", label = "Restore from Backup", icon = "  ", desc = "Restore a previous config backup" },
  }

  telescope.new({}, {
    prompt_title = "Export / Import",
    finder = finders.new_table({
      results = actions_list,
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
      title = "Action Info",
      define_preview = function(self, entry)
        if not entry or not entry.value then return end
        local lines = {
          entry.value.label,
          "",
          entry.value.desc,
        }

        if entry.value.id == "restore" then
          local backups = M.list_backups()
          if #backups > 0 then
            table.insert(lines, "")
            table.insert(lines, string.format("Available backups (%d):", #backups))
            for _, b in ipairs(backups) do
              table.insert(lines, string.format("  %s", b.name))
            end
          else
            table.insert(lines, "")
            table.insert(lines, "No backups available")
          end
        end

        vim.api.nvim_buf_set_lines(self.state.bufnr, 0, -1, false, lines)
        vim.bo[self.state.bufnr].filetype = "markdown"
      end,
    }),
    attach_mappings = function(prompt_bufnr, map)
      local function execute_action()
        local selection = action_state.get_selected_entry()
        actions.close(prompt_bufnr)

        if not selection or not selection.value then return end

        local action_id = selection.value.id

        if action_id == "export" then
          M.export_config()
        elseif action_id == "import" then
          M.import_config()
        elseif action_id == "backup" then
          M.backup_config()
        elseif action_id == "restore" then
          -- Show backup picker
          local backups = M.list_backups()
          if #backups == 0 then
            notify.warn("No backups available")
            return
          end

          -- Use vim.ui.select for backup selection
          vim.ui.select(backups, {
            prompt = "Select backup to restore:",
            format_item = function(item)
              return item.name
            end,
          }, function(choice)
            if choice then
              M.restore_config(choice.path)
            end
          end)
        end
      end

      map("i", "<CR>", execute_action)
      map("n", "<CR>", execute_action)
      map("n", "<2-LeftMouse>", execute_action)
      map("i", "<2-LeftMouse>", function()
        actions.select_default(prompt_bufnr)
      end)

      map("i", "<Esc>", function()
        actions.close(prompt_bufnr)
      end)
      map("n", "q", function()
        actions.close(prompt_bufnr)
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

return M

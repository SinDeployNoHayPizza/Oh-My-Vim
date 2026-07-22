---@class OhMyVimConfig
--- Configuration management: load, save, merge, validate, serialize.
--- The config module is the single source of truth for user preferences.
--- It merges defaults ← presets ← user overrides with clear precedence.
local defaults = require("ohmyvim.config.defaults")
local path = require("ohmyvim.utils.path")

local M = {}

--- Current config schema version (for future migrations).
M.schema_version = 1

--- In-memory config cache.
---@type table|nil
local _config = nil

--- Default config table (matches the schema in design.md).
---@return table
local function default_config()
  return {
    version = M.schema_version,
    theme = "tokyonight",
    presets = {},
    options = vim.deepcopy(defaults.options),
    keymaps = vim.deepcopy(defaults.keymaps),
    autocmds = vim.deepcopy(defaults.autocmds),
    lsp = {},
    formatters = {},
  }
end

--- Serialize a Lua value to a string representation.
--- Handles strings, numbers, booleans, tables, and nil.
---@param value any The value to serialize
---@param indent number Current indentation level (default 0)
---@return string
function M.serialize(value, indent)
  indent = indent or 0
  local rep = string.rep("  ", indent)
  local vtype = type(value)

  if value == nil then
    return "nil"
  elseif vtype == "string" then
    return string.format("%q", value)
  elseif vtype == "number" or vtype == "boolean" then
    return tostring(value)
  elseif vtype == "function" then
    return '"<function>"'
  elseif vtype == "table" then
    -- Check if this is an array-like table
    local max_idx = 0
    local count = 0
    for k, _ in pairs(value) do
      count = count + 1
      if type(k) == "number" and k > 0 and k == math.floor(k) then
        max_idx = math.max(max_idx, k)
      end
    end

    if count == max_idx and count > 0 then
      -- Array-like table
      local items = {}
      for i = 1, max_idx do
        table.insert(items, rep .. "  " .. M.serialize(value[i], indent + 1))
      end
      return "{\n" .. table.concat(items, ",\n") .. "\n" .. rep .. "}"
    else
      -- Dict-like or mixed table
      local items = {}
      -- Sort keys for deterministic output
      local keys = {}
      for k in pairs(value) do
        table.insert(keys, k)
      end
      table.sort(keys, function(a, b)
        return tostring(a) < tostring(b)
      end)

      for _, k in ipairs(keys) do
        local v = value[k]
        local key_str
        if type(k) == "string" and k:match("^[%a_][%w_]*$") then
          key_str = k
        else
          key_str = "[" .. M.serialize(k, indent) .. "]"
        end
        table.insert(items, rep .. "  " .. key_str .. " = " .. M.serialize(v, indent + 1))
      end
      return "{\n" .. table.concat(items, ",\n") .. "\n" .. rep .. "}"
    end
  end

  return '"<unknown>"'
end

--- Append serialized value lines to a lines table.
--- Splits multi-line serialize() output so each line is a separate array entry.
--- This avoids NUL-byte corruption when vim.fn.writefile writes embedded \n on Windows.
---@param lines string[] Output lines array (mutated)
---@param prefix string Left-hand side, e.g. "M.theme"
---@param value any The Lua value to serialize
local function append_serialized(lines, prefix, value)
  local serialized = M.serialize(value)
  local first = true
  for line in serialized:gmatch("([^\n]*)\n?") do
    if first then
      table.insert(lines, prefix .. " = " .. line)
      first = false
    else
      table.insert(lines, line)
    end
  end
end

--- Write config to disk as a human-readable Lua file.
---@param cfg table The config to save
---@return boolean success
local function write_config(cfg)
  local config_path = path.config_file()
  path.ensure_dir(path.ohmyvim_root())

  local lines = {
    "-- oh-my-vim configuration",
    string.format("-- Schema version: %d", M.schema_version),
    string.format("-- Generated: %s", os.date("%Y-%m-%dT%H:%M:%S")),
    "",
    "local M = {}",
    "",
  }

  -- Write each top-level field
  local field_order = { "version", "theme", "presets", "options", "keymaps", "lsp", "formatters" }
  for _, field in ipairs(field_order) do
    local value = cfg[field]
    if value ~= nil then
      append_serialized(lines, "M." .. field, value)
      table.insert(lines, "")
    end
  end

  -- Write any extra fields not in field_order
  for key, value in pairs(cfg) do
    local found = false
    for _, f in ipairs(field_order) do
      if f == key then
        found = true
        break
      end
    end
    if not found then
      append_serialized(lines, "M." .. key, value)
      table.insert(lines, "")
    end
  end

  table.insert(lines, "")
  table.insert(lines, "return M")

  local ok, err = pcall(vim.fn.writefile, lines, config_path)
  if not ok then
    vim.notify(
      string.format("[oh-my-vim] Failed to write config: %s", err),
      vim.log.levels.ERROR
    )
    return false
  end

  return true
end

--- Deep merge two tables. Source values override target values.
--- Only merges tables; non-table values from source replace target.
---@param target table Base table
---@param source table Override table
---@return table merged
function M.deep_merge(target, source)
  local result = vim.deepcopy(target)
  for key, value in pairs(source) do
    if type(value) == "table" and type(result[key]) == "table" then
      result[key] = M.deep_merge(result[key], value)
    else
      result[key] = vim.deepcopy(value)
    end
  end
  return result
end

--- Validate a config table against the expected schema.
--- Returns true if valid, or false + list of errors.
---@param cfg table Config to validate
---@return boolean valid
---@return string[] errors List of validation error messages
function M.validate(cfg)
  local errors = {}

  if type(cfg) ~= "table" then
    return false, { "Config must be a table" }
  end

  -- Version check
  if cfg.version ~= nil and type(cfg.version) ~= "number" then
    table.insert(errors, "config.version must be a number")
  end

  -- Theme check
  if cfg.theme ~= nil and type(cfg.theme) ~= "string" then
    table.insert(errors, "config.theme must be a string")
  end

  -- Presets check
  if cfg.presets ~= nil then
    if type(cfg.presets) ~= "table" then
      table.insert(errors, "config.presets must be a table")
    else
      for i, preset in ipairs(cfg.presets) do
        if type(preset) ~= "string" then
          table.insert(errors, string.format("config.presets[%d] must be a string", i))
        end
      end
    end
  end

  -- Options check
  if cfg.options ~= nil and type(cfg.options) ~= "table" then
    table.insert(errors, "config.options must be a table")
  end

  -- Keymaps check
  if cfg.keymaps ~= nil then
    if type(cfg.keymaps) ~= "table" then
      table.insert(errors, "config.keymaps must be a table")
    else
      for i, km in ipairs(cfg.keymaps) do
        if type(km) ~= "table" then
          table.insert(errors, string.format("config.keymaps[%d] must be a table", i))
        elseif #km < 3 then
          table.insert(errors, string.format("config.keymaps[%d] needs at least {mode, lhs, rhs}", i))
        end
      end
    end
  end

  return #errors == 0, errors
end

--- Load config from disk, merging with defaults.
--- Returns cached config if already loaded.
---@return table config
function M.load()
  if _config then
    return _config
  end

  local base = default_config()

  -- Try to load user config
  local config_path = path.config_file()
  if path.exists(config_path) then
    local ok, user_config = pcall(dofile, config_path)
    if ok and type(user_config) == "table" then
      -- Validate before merging
      local valid, errors = M.validate(user_config)
      if not valid then
        vim.notify(
          string.format("[oh-my-vim] Config validation failed:\n%s", table.concat(errors, "\n")),
          vim.log.levels.WARN
        )
        -- Continue with defaults but notify user
      else
        -- Merge user config over defaults
        base = M.deep_merge(base, user_config)
      end
    else
      vim.notify(
        string.format("[oh-my-vim] Failed to load config: %s", tostring(user_config)),
        vim.log.levels.WARN
      )
    end
  end

  _config = base
  return _config
end

--- Save the current config to disk.
---@return boolean success
function M.save()
  if not _config then
    _config = default_config()
  end
  return write_config(_config)
end

--- Get the current config (loading from disk if needed).
---@return table
function M.get()
  return M.load()
end

--- Update config fields and save.
---@param updates table Key-value pairs to merge into config
---@return boolean success
function M.update(updates)
  local cfg = M.load()
  _config = M.deep_merge(cfg, updates)
  return M.save()
end

--- Reset config to defaults and save.
---@return boolean success
function M.reset()
  _config = default_config()
  return M.save()
end

--- Get a specific config value by dot-separated path.
--- Example: M.get_option("options.tabwidth") returns tabwidth.
---@param dotpath string Dot-separated path
---@return any value
function M.get_option(dotpath)
  local cfg = M.load()
  local parts = {}
  for part in dotpath:gmatch("[^%.]+") do
    table.insert(parts, part)
  end

  local current = cfg
  for _, part in ipairs(parts) do
    if type(current) ~= "table" then
      return nil
    end
    current = current[part]
  end

  return current
end

return M

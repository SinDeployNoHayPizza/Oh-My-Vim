---@class OhMyVimState
--- Runtime state management for oh-my-vim.
--- Tracks version, first-run flag, active presets, and theme state.
--- Persisted to state.lua in the oh-my-vim user data directory.
local path = require("ohmyvim.utils.path")

local M = {}

--- Current oh-my-vim version.
M.version = "0.1.0"

--- Default state table.
---@return table
local function default_state()
  return {
    version = M.version,
    first_run = true,
    installed_at = os.time(),
    active_theme = "tokyonight",
    active_presets = {},
    last_config_version = 0,
    setup_complete = false,
  }
end

--- In-memory state cache. Loaded once, written back on save.
---@type table|nil
local _state = nil

--- Load the state from disk.
--- Returns the cached state if already loaded.
---@return table state
function M.load()
  if _state then
    return _state
  end

  local state_path = path.state_file()
  local ok, state = pcall(dofile, state_path)
  if ok and type(state) == "table" then
    _state = state
    return _state
  end

  -- First run or corrupted state — initialize defaults
  _state = default_state()
  return _state
end

--- Save the current state to disk.
--- Ensures the oh-my-vim directory exists before writing.
---@return boolean success
function M.save()
  if not _state then
    _state = default_state()
  end

  local state_path = path.state_file()
  path.ensure_dir(path.ohmyvim_root())

  -- Serialize state as a Lua table
  local lines = { "-- oh-my-vim state file", "-- AUTO-GENERATED — do not edit manually", "local M = {}" }

  for key, value in pairs(_state) do
    local value_str
    local vtype = type(value)
    if vtype == "string" then
      value_str = string.format('%q', value)
    elseif vtype == "number" or vtype == "boolean" then
      value_str = tostring(value)
    elseif vtype == "table" then
      -- Serialize simple array tables
      local items = {}
      for _, item in ipairs(value) do
        table.insert(items, string.format("%q", item))
      end
      value_str = "{ " .. table.concat(items, ", ") .. " }"
    else
      -- Skip non-serializable values
      goto continue
    end

    table.insert(lines, string.format("M.%s = %s", key, value_str))
    ::continue::
  end

  table.insert(lines, "")
  table.insert(lines, "return M")

  local write_ok, write_err = pcall(vim.fn.writefile, lines, state_path)
  if not write_ok then
    vim.notify(
      string.format("[oh-my-vim] Failed to save state: %s", write_err),
      vim.log.levels.ERROR
    )
    return false
  end

  return true
end

--- Get the current value of a state field.
---@param key string State key
---@return any value
function M.get(key)
  local state = M.load()
  return state[key]
end

--- Set a state field and persist to disk.
---@param key string State key
---@param value any New value
---@return boolean success
function M.set(key, value)
  local state = M.load()
  state[key] = value
  return M.save()
end

--- Check if this is the first run.
---@return boolean
function M.is_first_run()
  return M.get("first_run") == true
end

--- Mark first run as complete.
---@return boolean success
function M.mark_setup_complete()
  local state = M.load()
  state.first_run = false
  state.setup_complete = true
  state.installed_at = state.installed_at or os.time()
  return M.save()
end

--- Get the list of active presets.
---@return string[]
function M.get_active_presets()
  return M.get("active_presets") or {}
end

--- Set the active presets list.
---@param presets string[] List of preset names
---@return boolean success
function M.set_active_presets(presets)
  return M.set("active_presets", presets)
end

--- Get the active theme name.
---@return string
function M.get_active_theme()
  return M.get("active_theme") or "tokyonight"
end

--- Set the active theme.
---@param theme string Theme name
---@return boolean success
function M.set_active_theme(theme)
  return M.set("active_theme", theme)
end

--- Increment the config version counter.
---@return boolean success
function M.bump_config_version()
  local state = M.load()
  state.last_config_version = (state.last_config_version or 0) + 1
  return M.save()
end

--- Reset state to defaults (useful for re-running setup).
---@return boolean success
function M.reset()
  _state = default_state()
  return M.save()
end

return M

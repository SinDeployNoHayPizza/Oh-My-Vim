---@class OhMyVimThemes.Registry
--- Theme registry: discover, register, and retrieve theme definitions.
--- Built-in themes live in ohmyvim/themes/<name>.lua.
--- Custom themes can be registered at runtime.
local path = require("ohmyvim.utils.path")
local notify = require("ohmyvim.utils.notify")

local M = {}

--- Built-in theme names (matching files in ohmyvim/themes/).
M.builtin = {
  "catppuccin",
  "tokyonight",
  "gruvbox",
  "rose-pine",
  "ohmyvim-dark",
}

--- In-memory registry cache: name → theme definition table.
---@type table<string, table>
local _registry = {}

--- Custom theme registration map (user-registered themes).
---@type table<string, string>
local _custom = {}

--- Register a theme definition by name.
---@param name string Unique theme name
---@param definition table Theme definition (colors, highlights function, etc.)
function M.register(name, definition)
  if type(definition) ~= "table" then
    notify.warn(string.format("Theme '%s' definition must be a table", name))
    return
  end
  if not definition.name then
    definition.name = name
  end
  _registry[name] = definition
end

--- Register a custom theme by file path.
---@param name string Theme name
---@param file_path string Absolute path to the theme Lua file
function M.register_file(name, file_path)
  if not path.exists(file_path) then
    notify.warn(string.format("Theme file not found: %s", file_path))
    return false
  end
  _custom[name] = file_path
  return true
end

--- Resolve a theme definition by name.
--- Checks: custom registry → built-in → custom file.
---@param name string Theme name
---@return table|nil definition Theme definition, or nil if not found
function M.get(name)
  -- Check in-memory registry first
  if _registry[name] then
    return _registry[name]
  end

  -- Check custom registered file
  if _custom[name] then
    local ok, def = pcall(dofile, _custom[name])
    if ok and type(def) == "table" then
      _registry[name] = def
      return def
    end
  end

  -- Check built-in themes
  for _, builtin_name in ipairs(M.builtin) do
    if builtin_name == name then
      local ok, def = pcall(require, "ohmyvim.themes." .. name)
      if ok and type(def) == "table" then
        _registry[name] = def
        return def
      end
    end
  end

  -- Check user themes directory
  local user_theme = path.join(path.themes_dir(), name .. ".lua")
  if path.exists(user_theme) then
    local ok, def = pcall(dofile, user_theme)
    if ok and type(def) == "table" then
      _registry[name] = def
      return def
    end
  end

  return nil
end

--- List all available theme names (built-in + custom registered + user files).
---@return string[] names Sorted list of available theme names
function M.list()
  local seen = {}
  local names = {}

  -- Built-in
  for _, name in ipairs(M.builtin) do
    if not seen[name] then
      table.insert(names, name)
      seen[name] = true
    end
  end

  -- Custom registered files
  for name, _ in pairs(_custom) do
    if not seen[name] then
      table.insert(names, name)
      seen[name] = true
    end
  end

  -- In-memory registered
  for name, _ in pairs(_registry) do
    if not seen[name] then
      table.insert(names, name)
      seen[name] = true
    end
  end

  -- User themes directory
  local themes_dir = path.themes_dir()
  if path.exists(themes_dir) then
    local ok, iter = pcall(vim.fs.dir, themes_dir)
    if ok then
      for fname, ftype in iter do
        if ftype == "file" and fname:match("%.lua$") then
          local tname = fname:gsub("%.lua$", "")
          if not seen[tname] then
            table.insert(names, tname)
            seen[tname] = true
          end
        end
      end
    end
  end

  table.sort(names)
  return names
end

--- Check if a theme exists by name.
---@param name string Theme name
---@return boolean exists
function M.has(name)
  return M.get(name) ~= nil
end

return M

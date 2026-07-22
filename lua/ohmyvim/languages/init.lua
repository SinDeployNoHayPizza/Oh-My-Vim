---@class OhMyVimLanguages
--- Language registry: register/load languages, per-filetype wiring,
--- language activation API.
--- Each language module exports { name, lsp, dap, formatter, treesitter, keymaps }.
--- Languages are registered at require-time and activated by the preset manager.
local notify = require("ohmyvim.utils.notify")

local M = {}

---@type table<string, table>
local _registry = {}

--- Currently active language names (set by preset activation).
---@type string[]
local _active = {}

--- Register a language definition.
--- Called by each language module (e.g., require("ohmyvim.languages.typescript")).
---@param lang table Language definition table
function M.register(lang)
  if not lang or not lang.name then
    notify.warn("Language registration failed: missing name")
    return
  end
  _registry[lang.name] = lang
end

--- Get a language definition by name.
---@param name string Language name (e.g., "typescript", "java")
---@return table|nil lang
function M.get(name)
  return _registry[name]
end

--- Get all registered language names.
---@return string[] names
function M.list()
  local names = {}
  for name in pairs(_registry) do
    table.insert(names, name)
  end
  table.sort(names)
  return names
end

--- Get all registered language definitions.
---@return table[] langs
function M.all()
  local langs = {}
  for _, lang in pairs(_registry) do
    table.insert(langs, lang)
  end
  return langs
end

--- Activate one or more languages by name.
--- Updates the active list (last-activated-wins for conflicts).
---@param names string|string[] Language name(s) to activate
function M.activate(names)
  if type(names) == "string" then
    names = { names }
  end

  for _, name in ipairs(names) do
    if not _registry[name] then
      notify.warn(string.format("Language '%s' not registered", name))
    else
      -- Add to active list if not already present
      local found = false
      for _, active_name in ipairs(_active) do
        if active_name == name then
          found = true
          break
        end
      end
      if not found then
        table.insert(_active, name)
      end
    end
  end
end

--- Deactivate a language.
---@param name string Language name to deactivate
function M.deactivate(name)
  for i, active_name in ipairs(_active) do
    if active_name == name then
      table.remove(_active, i)
      break
    end
  end
end

--- Get currently active language names.
---@return string[] names
function M.get_active()
  local result = {}
  for _, name in ipairs(_active) do
    table.insert(result, name)
  end
  return result
end

--- Get active language definitions.
---@return table[] langs
function M.get_active_defs()
  local defs = {}
  for _, name in ipairs(_active) do
    if _registry[name] then
      table.insert(defs, _registry[name])
    end
  end
  return defs
end

--- Reset active languages (useful for preset switching).
function M.reset_active()
  _active = {}
end

return M

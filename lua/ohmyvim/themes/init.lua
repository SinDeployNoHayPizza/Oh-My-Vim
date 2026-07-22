---@class OhMyVimThemes
--- Theme engine: compile, cache, apply, and switch themes.
--- Integrates with the registry for discovery and cache for performance.
local registry = require("ohmyvim.themes.registry")
local cache = require("ohmyvim.themes.cache")
local notify = require("ohmyvim.utils.notify")
local path = require("ohmyvim.utils.path")

local M = {}

--- Current active theme name (in-memory).
---@type string|nil
local _current_theme = nil

--- Original highlights saved before live preview (for restoration).
---@type table|nil
local _saved_highlights = nil

--- Compile a theme definition table into flat highlight groups.
---@param definition table Theme definition with colors and highlights function
---@return table highlights Flat table of highlight group definitions
function M.compile(definition)
  if type(definition) ~= "table" then
    notify.warn("Invalid theme definition: expected table")
    return {}
  end

  local colors = definition.colors or {}
  local highlights_fn = definition.highlights

  if type(highlights_fn) ~= "function" then
    notify.warn(
      string.format("Theme '%s' missing highlights function", definition.name or "unknown")
    )
    return {}
  end

  local ok, highlights = pcall(highlights_fn, colors)
  if not ok then
    notify.error(
      string.format("Failed to compile theme '%s': %s", definition.name or "unknown", tostring(highlights))
    )
    return {}
  end

  return highlights
end

--- Reset all highlights before applying a new theme.
--- Without this, old highlight groups bleed through.
local function reset_highlights()
  vim.cmd("highlight clear")
  if vim.fn.exists("syntax_on") == 1 then
    vim.cmd("syntax reset")
  end
end

--- Apply compiled highlight groups to Neovim.
---@param highlights table Flat table of highlight group definitions
function M.apply_highlights(highlights)
  for hl_name, hl_def in pairs(highlights) do
    local ok, err = pcall(vim.api.nvim_set_hl, 0, hl_name, hl_def)
    if not ok then
      vim.notify(
        string.format("[oh-my-vim] Failed to set highlight '%s': %s", hl_name, tostring(err)),
        vim.log.levels.DEBUG
      )
    end
  end
end

--- Apply a theme by name.
--- Uses cache if valid, otherwise compiles and caches.
---@param name string Theme name
---@return boolean success
function M.apply(name)
  local definition = registry.get(name)
  if not definition then
    notify.error(string.format("Theme '%s' not found", name))
    return false
  end

  local highlights

  -- Reset highlights before applying any theme (cached or fresh)
  reset_highlights()

  -- Try cache first (skip cache validation — always compile fresh for reliability)
  highlights = cache.read(name)
  if highlights and next(highlights) then
    -- Set vim.g colorscheme name (plugins check this)
    vim.g.colors_name = name
    M.apply_highlights(highlights)
    _current_theme = name
    notify.info(string.format("Applied theme (cached): %s", name))
    return true
  end

  -- Compile fresh
  highlights = M.compile(definition)
  if next(highlights) then
    cache.write(name, highlights)
  end

  -- Apply highlights
  if next(highlights) then
    -- Set vim.g colorscheme name (plugins check this)
    vim.g.colors_name = name

    M.apply_highlights(highlights)
    _current_theme = name

    notify.info(string.format("Applied theme: %s", name))
    return true
  end

  notify.error(string.format("Theme '%s' produced no highlights", name))
  return false
end

--- Switch theme via vim.cmd('colorscheme') wrapper.
--- This applies the theme AND sets the colorscheme variable.
---@param name string Theme name
---@return boolean success
function M.switch(name)
  local ok = M.apply(name)
  if ok then
    -- Persist to state
    local state = require("ohmyvim.config.state")
    state.set_active_theme(name)

    -- Persist to config
    local config = require("ohmyvim.config")
    config.update({ theme = name })
  end
  return ok
end

--- Get the current active theme name.
---@return string|nil name
function M.current()
  return _current_theme
end

--- Get available themes as a formatted list for pickers.
---@return table[] entries Array of { name, display, value } for Telescope
function M.list_for_picker()
  local themes = registry.list()
  local entries = {}
  for _, name in ipairs(themes) do
    local def = registry.get(name)
    local display = name
    if def then
      local variant = def.variant or ""
      local author = def.author or ""
      if variant ~= "" and author ~= "" then
        display = string.format("%s (%s) — %s", name, variant, author)
      elseif variant ~= "" then
        display = string.format("%s (%s)", name, variant)
      elseif author ~= "" then
        display = string.format("%s — %s", name, author)
      end
    end
    table.insert(entries, {
      name = name,
      display = display,
      value = name,
    })
  end
  return entries
end

--- Start live preview: save current highlights.
function M.preview_start()
  _saved_highlights = vim.api.nvim_get_hl(0, {})
end

--- Apply a preview candidate theme temporarily.
---@param name string Theme name to preview
function M.preview_apply(name)
  local definition = registry.get(name)
  if not definition then return end

  local highlights = M.compile(definition)
  if next(highlights) then
    M.apply_highlights(highlights)
    vim.g.colors_name = name
  end
end

--- Stop preview and restore original highlights.
function M.preview_stop()
  if _saved_highlights then
    vim.cmd("highlight clear")
    vim.cmd("syntax reset")

    for hl_name, hl_def in pairs(_saved_highlights) do
      pcall(vim.api.nvim_set_hl, 0, hl_name, hl_def)
    end

    -- Restore original colorscheme name
    if _current_theme then
      vim.g.colors_name = _current_theme
    end

    _saved_highlights = nil
  end
end

--- Rebuild all theme caches (force recompilation).
function M.rebuild_caches()
  cache.invalidate_all()
  local themes = registry.list()
  local count = 0
  for _, name in ipairs(themes) do
    local definition = registry.get(name)
    if definition then
      local highlights = M.compile(definition)
      if next(highlights) then
        cache.write(name, highlights)
        count = count + 1
      end
    end
  end
  notify.info(string.format("Rebuilt %d theme caches", count))
end

return M

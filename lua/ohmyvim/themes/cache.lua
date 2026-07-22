---@class OhMyVimThemes.Cache
--- Theme cache management: read/write compiled theme files, invalidation via mtime/version.
--- Cache location: ~/.oh-my-vim/cache/theme_<name>.lua
local path = require("ohmyvim.utils.path")

local M = {}

--- Cache schema version — bump to force rebuild all caches.
M.schema_version = 1

--- Get the cache file path for a given theme name.
---@param name string Theme name
---@return string cache_path
function M.cache_path(name)
  return path.join(path.ohmyvim_cache_dir(), "theme_" .. name .. ".lua")
end

--- Check if a cache file exists and is valid.
--- Invalidates if: missing, schema version mismatch, or source newer than cache.
---@param name string Theme name
---@param source_path string|nil Path to the theme source file
---@return boolean valid
function M.is_valid(name, source_path)
  local cp = M.cache_path(name)

  -- Check cache file exists
  if not path.exists(cp) then
    return false
  end

  -- Load cache header (first few lines)
  local ok, cache_header = pcall(function()
    local f = io.open(cp, "r")
    if not f then return nil end
    local content = f:read("*a")
    f:close()
    -- Extract version from header comment
    local version = content:match("%-%- Schema version: (%d+)")
    return { version = version and tonumber(version) }
  end)

  if not ok or not cache_header then
    return false
  end

  -- Schema version mismatch
  if cache_header.version ~= M.schema_version then
    return false
  end

  -- Source file is newer than cache (invalidation)
  if source_path and path.exists(source_path) then
    local cache_stat = vim.loop.fs_stat(cp)
    local source_stat = vim.loop.fs_stat(source_path)
    if cache_stat and source_stat and source_stat.mtime.sec > cache_stat.mtime.sec then
      return false
    end
  end

  return true
end

--- Read a compiled theme cache file.
---@param name string Theme name
---@return table|nil highlights Compiled highlight groups, or nil on failure
function M.read(name)
  local cp = M.cache_path(name)
  local ok, highlights = pcall(dofile, cp)
  if ok and type(highlights) == "table" then
    return highlights
  end
  return nil
end

--- Write a compiled theme to the cache file.
---@param name string Theme name
---@param highlights table Compiled highlight groups
---@return boolean success
function M.write(name, highlights)
  local cp = M.cache_path(name)
  path.ensure_dir(path.ohmyvim_cache_dir())

  local lines = {
    "-- oh-my-vim theme cache",
    string.format("-- Auto-generated. Do not edit."),
    string.format("-- Theme: %s", name),
    string.format("-- Schema version: %d", M.schema_version),
    string.format("-- Compiled: %s", os.date("%Y-%m-%dT%H:%M:%S")),
    "",
    "local M = {}",
    "",
  }

  -- Sort highlight group names for deterministic output
  local keys = {}
  for k in pairs(highlights) do
    table.insert(keys, k)
  end
  table.sort(keys)

  for _, hl_name in ipairs(keys) do
    local hl = highlights[hl_name]
    local parts = {}
    for prop, val in pairs(hl) do
      if type(val) == "string" then
        table.insert(parts, string.format('%s = "%s"', prop, val))
      elseif type(val) == "boolean" then
        table.insert(parts, string.format("%s = %s", prop, tostring(val)))
      elseif type(val) == "table" then
        -- nested table (e.g., link, override)
        local inner = {}
        for ik, iv in pairs(val) do
          table.insert(inner, string.format('%s = "%s"', ik, tostring(iv)))
        end
        table.insert(parts, string.format("{ %s }", table.concat(inner, ", ")))
      end
    end
    table.insert(lines, string.format('M["%s"] = { %s }', hl_name, table.concat(parts, ", ")))
  end

  table.insert(lines, "")
  table.insert(lines, "return M")

  local write_ok, write_err = pcall(vim.fn.writefile, lines, cp)
  if not write_ok then
    vim.notify(
      string.format("[oh-my-vim] Failed to write theme cache: %s", write_err),
      vim.log.levels.ERROR
    )
    return false
  end

  return true
end

--- Delete a cached theme file.
---@param name string Theme name
---@return boolean success
function M.invalidate(name)
  local cp = M.cache_path(name)
  if path.exists(cp) then
    local ok, err = pcall(os.remove, cp)
    return ok
  end
  return true
end

--- Invalidate all cached themes.
---@return boolean success
function M.invalidate_all()
  local cache_dir = path.ohmyvim_cache_dir()
  if not path.exists(cache_dir) then
    return true
  end

  local ok, iter = pcall(vim.fs.dir, cache_dir)
  if not ok then return false end

  for name, type in iter do
    if type == "file" and name:match("^theme_.*%.lua$") then
      pcall(os.remove, path.join(cache_dir, name))
    end
  end
  return true
end

return M

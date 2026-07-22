---@class OhMyVimPath
--- Windows-first path utilities using vim.fn.stdpath().
--- Never hardcodes paths — always derives from Neovim's XDG-like layout.
local M = {}

--- Resolve the Neovim config directory (XDG_CONFIG_HOME).
--- Windows: ~/AppData/Local/nvim
---@return string
function M.config_dir()
  return vim.fn.stdpath("config")
end

--- Resolve the Neovim data directory (XDG_DATA_HOME).
--- Windows: ~/AppData/Local/nvim-data
---@return string
function M.data_dir()
  return vim.fn.stdpath("data")
end

--- Resolve the Neovim state directory (XDG_STATE_HOME).
--- Windows: ~/AppData/Local/nvim
---@return string
function M.state_dir()
  return vim.fn.stdpath("state")
end

--- Resolve the Neovim cache directory (XDG_CACHE_HOME).
--- Windows: $TEMP/nvim
---@return string
function M.cache_dir()
  return vim.fn.stdpath("cache")
end

--- Resolve the oh-my-vim user data root (~/.oh-my-vim/).
--- Lives inside stdpath('config') for easy portability.
---@return string
function M.ohmyvim_root()
  return M.config_dir() .. "/.oh-my-vim"
end

--- Resolve the oh-my-vim backup directory.
---@return string
function M.backup_dir()
  return M.ohmyvim_root() .. "/backup"
end

--- Resolve the oh-my-vim export directory.
---@return string
function M.export_dir()
  return M.ohmyvim_root() .. "/export"
end

--- Resolve the oh-my-vim cache directory (for theme caches, etc.).
---@return string
function M.ohmyvim_cache_dir()
  return M.ohmyvim_root() .. "/cache"
end

--- Resolve the oh-my-vim state directory (sessions, runtime state).
---@return string
function M.ohmyvim_state_dir()
  return M.ohmyvim_root() .. "/state"
end

--- Resolve the user themes directory.
---@return string
function M.themes_dir()
  return M.ohmyvim_root() .. "/themes"
end

--- Resolve the user config file path.
---@return string
function M.config_file()
  return M.ohmyvim_root() .. "/config.lua"
end

--- Resolve the state file path.
---@return string
function M.state_file()
  return M.ohmyvim_root() .. "/state.lua"
end

--- Join path segments using Neovim's normalized forward slashes.
--- vim.fn.stdpath() returns backslash paths on Windows internally,
--- but Neovim normalizes forward slashes throughout its API.
---@param ... string Path segments to join
---@return string
function M.join(...)
  local args = { ... }
  if #args == 0 then
    return ""
  end

  local result = args[1]
  for i = 2, #args do
    local segment = args[i]
    -- Strip leading separator from segment to avoid double separators
    if segment:sub(1, 1) == "/" or segment:sub(1, 1) == "\\" then
      segment = segment:sub(2)
    end
    -- Strip trailing separator from result to avoid double separators
    local last_char = result:sub(-1)
    if last_char == "/" or last_char == "\\" then
      result = result:sub(1, -2)
    end
    result = result .. "/" .. segment
  end
  return result
end

--- Validate that a path exists on the filesystem.
---@param path string Path to check
---@return boolean exists
function M.exists(path)
  local stat = vim.loop.fs_stat(path)
  return stat ~= nil
end

--- Ensure a directory exists, creating it recursively if necessary.
---@param path string Directory path to create
---@return boolean success
function M.ensure_dir(path)
  local ok, err = pcall(vim.fn.mkdir, path, "p")
  if not ok then
    vim.notify(
      string.format("Failed to create directory: %s (%s)", path, err),
      vim.log.levels.ERROR
    )
    return false
  end
  return true
end

--- Get the Neovim config file path (init.lua).
---@return string
function M.nvim_init()
  return M.join(M.config_dir(), "init.lua")
end

return M

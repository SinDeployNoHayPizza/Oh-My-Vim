---@class OhMyVimPlugins
--- lazy.nvim wrapper: bootstrap, configure, and load plugin specs.
--- Plugin specs live in separate files under ohmyvim/plugins/.
--- lazy.nvim auto-discovers them by convention: require("ohmyvim.plugins").
local path = require("ohmyvim.utils.path")
local notify = require("ohmyvim.utils.notify")

local M = {}

--- All plugin spec modules loaded by lazy.nvim.
--- Each file returns a list of lazy.nvim spec tables.
local plugin_modules = {
  "ohmyvim.plugins.editor",
  "ohmyvim.plugins.ui",
  "ohmyvim.plugins.lsp",
  "ohmyvim.plugins.treesitter",
  "ohmyvim.plugins.telescope",
  "ohmyvim.plugins.completion",
}

--- Collect plugin specs from all registered modules.
--- Each module returns a table of spec tables (or a single spec table).
---@return table[] specs Flat list of lazy.nvim plugin specs
local function collect_specs()
  local specs = {}
  for _, mod_name in ipairs(plugin_modules) do
    local ok, mod = pcall(require, mod_name)
    if ok and type(mod) == "table" then
      -- Module can return { spec1, spec2, ... } or { specs = { ... } }
      if mod.specs then
        for _, spec in ipairs(mod.specs) do
          table.insert(specs, spec)
        end
      elseif #mod > 0 then
        for _, spec in ipairs(mod) do
          table.insert(specs, spec)
        end
      end
    else
      notify.warn(
        string.format("Failed to load plugin module '%s': %s", mod_name, tostring(mod))
      )
    end
  end
  return specs
end

--- Set up lazy.nvim with oh-my-vim plugin configuration.
--- Called from ohmyvim.setup() after bootstrap_lazy().
function M.setup()
  local lazypath = vim.fn.stdpath("data") .. "/lazy/lazy.nvim"
  if not vim.loop.fs_stat(lazypath) then
    notify.error("lazy.nvim not found — bootstrap failed")
    return false
  end

  local specs = collect_specs()

  local ok, lazy = pcall(require, "lazy")
  if not ok then
    notify.error("Failed to load lazy.nvim: " .. tostring(lazy))
    return false
  end

  lazy.setup(specs, {
    defaults = { lazy = true },
    lockfile = vim.fn.stdpath("config") .. "/lazy-lock.json",
    ui = {
      border = "rounded",
      title = "oh-my-vim plugins",
      title_pos = "center",
    },
    performance = {
      rtp = {
        disabled_plugins = {
          "gzip",
          "tarPlugin",
          "tohtml",
          "tutor",
          "zipPlugin",
        },
      },
    },
    change_detection = {
      notify = true,
    },
  })

  return true
end

--- Get a list of all loaded plugin names.
---@return string[] names
function M.loaded()
  local ok, lazy = pcall(require, "lazy")
  if not ok then return {} end
  local plugins = lazy.plugins()
  local names = {}
  for _, p in ipairs(plugins) do
    if p._.loaded then
      table.insert(names, p.name)
    end
  end
  return names
end

--- Get a list of all installed (but not necessarily loaded) plugin names.
---@return string[] names
function M.installed()
  local ok, lazy = pcall(require, "lazy")
  if not ok then return {} end
  local plugins = lazy.plugins()
  local names = {}
  for _, p in ipairs(plugins) do
    table.insert(names, p.name)
  end
  return names
end

return M

---@class OhMyVimHealth
--- :checkhealth ohmyvim integration.
--- Checks Neovim version, Git, lazy.nvim, theme cache, and active presets.
local M = {}

--- Start a health check section.
---@param name string Section name
---@param status string "ok", "warn", or "error"
---@param message string Description
local function report(name, status, message)
  if status == "ok" then
    vim.health.ok(string.format("[%s] %s", name, message))
  elseif status == "warn" then
    vim.health.warn(string.format("[%s] %s", name, message))
  else
    vim.health.error(string.format("[%s] %s", name, message))
  end
end

--- Check Neovim version >= 0.9.
local function check_nvim_version()
  local version = vim.version()
  local version_str = string.format("%d.%d.%d", version.major, version.minor, version.patch)

  if version.major > 0 or (version.major == 0 and version.minor >= 9) then
    report("neovim", "ok", string.format("Neovim version %s (>= 0.9)", version_str))
  else
    report("neovim", "error", string.format(
      "Neovim %s is too old. Version 0.9+ required.\n"
      .. "  Install from: https://github.com/neovim/neovim/releases",
      version_str
    ))
  end
end

--- Check Git installation.
local function check_git()
  local git_path = vim.fn.exepath("git")
  if git_path == "" then
    report("git", "error",
      "Git is not installed or not in PATH.\n"
      .. "  Install from: https://git-scm.com/download/win"
    )
    return
  end

  local ok, output = pcall(vim.fn.system, { "git", "--version" })
  if ok and vim.v.shell_error == 0 then
    local version = output:gsub("\n$", "")
    report("git", "ok", string.format("Git found: %s", version))
  else
    report("git", "warn", "Git found but version check failed")
  end
end

--- Check lazy.nvim status.
local function check_lazy()
  local lazypath = vim.fn.stdpath("data") .. "/lazy/lazy.nvim"

  if not vim.loop.fs_stat(lazypath) then
    report("lazy.nvim", "error",
      "lazy.nvim is not installed.\n"
      .. "  Run: git clone --filter=blob:none https://github.com/folke/lazy.nvim.git --branch=stable "
      .. lazypath
    )
    return
  end

  local ok, lazy = pcall(require, "lazy")
  if not ok then
    report("lazy.nvim", "error", "lazy.nvim installed but failed to load: " .. tostring(lazy))
    return
  end

  local plugins = lazy.plugins()
  local loaded = 0
  local installed = 0

  for _, p in ipairs(plugins) do
    installed = installed + 1
    if p._.loaded then
      loaded = loaded + 1
    end
  end

  report("lazy.nvim", "ok", string.format(
    "lazy.nvim loaded — %d plugins installed, %d loaded",
    installed,
    loaded
  ))

  -- Check for updates
  local outdated = 0
  for _, p in ipairs(plugins) do
    if p._.needs_update then
      outdated = outdated + 1
    end
  end

  if outdated > 0 then
    report("lazy.nvim", "warn", string.format(
      "%d plugin(s) have updates available. Run :Lazy sync",
      outdated
    ))
  end
end

--- Check theme cache validity.
local function check_theme_cache()
  local ok_config, config = pcall(require, "ohmyvim.config")
  if not ok_config then
    report("theme", "warn", "Config module not loaded — cannot check theme")
    return
  end

  local cfg = config.get()
  local theme_name = cfg.theme or "tokyonight"

  -- Check if theme is registered
  local ok_registry, registry = pcall(require, "ohmyvim.themes.registry")
  if not ok_registry then
    report("theme", "warn", "Theme registry not available")
    return
  end

  local definition = registry.get(theme_name)
  if not definition then
    report("theme", "error", string.format(
      "Theme '%s' is configured but not registered.\n"
      .. "  Available themes: %s",
      theme_name,
      table.concat(registry.list(), ", ")
    ))
    return
  end

  -- Check cache
  local ok_cache, cache = pcall(require, "ohmyvim.themes.cache")
  if ok_cache then
    local source_path = nil
    for _, builtin in ipairs(registry.builtin) do
      if builtin == theme_name then
        local ok_mod, mod = pcall(require, "ohmyvim.themes." .. theme_name)
        if ok_mod and mod then
          source_path = debug.getinfo(mod).source
          if source_path then
            source_path = source_path:gsub("^@", "")
          end
        end
        break
      end
    end

    if cache.is_valid(theme_name, source_path) then
      report("theme", "ok", string.format("Theme '%s' cache is valid", theme_name))
    else
      report("theme", "warn", string.format(
        "Theme '%s' cache is invalid or missing. Will recompile on next apply.",
        theme_name
      ))
    end
  else
    report("theme", "warn", "Theme cache module not available")
  end
end

--- Check active presets.
local function check_presets()
  local ok_state, state = pcall(require, "ohmyvim.config.state")
  if not ok_state then
    report("presets", "warn", "State module not available")
    return
  end

  local active = state.get_active_presets()

  if #active == 0 then
    report("presets", "ok", "No presets active (using base config)")
    return
  end

  -- Validate each active preset is still registered
  local ok_presets, presets = pcall(require, "ohmyvim.presets")
  if not ok_presets then
    report("presets", "warn", "Presets module not available")
    return
  end

  local valid = {}
  local invalid = {}

  for _, name in ipairs(active) do
    local def = presets.get(name)
    if def then
      table.insert(valid, name)
    else
      table.insert(invalid, name)
    end
  end

  if #invalid > 0 then
    report("presets", "error", string.format(
      "Active presets not found (removed or corrupted): %s\n"
      .. "  Run :OhMyVim presets to see available presets",
      table.concat(invalid, ", ")
    ))
  end

  if #valid > 0 then
    report("presets", "ok", string.format(
      "Active presets: %s",
      table.concat(valid, ", ")
    ))
  end
end

--- Check oh-my-vim configuration integrity.
local function check_config()
  local ok, config = pcall(require, "ohmyvim.config")
  if not ok then
    report("config", "error", "Config module failed to load: " .. tostring(config))
    return
  end

  local cfg = config.get()
  local valid, errors = config.validate(cfg)

  if valid then
    report("config", "ok", "Configuration is valid")
  else
    report("config", "error", string.format(
      "Configuration validation failed:\n  %s",
      table.concat(errors, "\n  ")
    ))
  end

  -- Check config file exists on disk
  local path = require("ohmyvim.utils.path")
  if path.exists(path.config_file()) then
    report("config", "ok", "Config file exists: " .. path.config_file())
  else
    report("config", "warn", "No user config file — using defaults")
  end
end

--- Check state file integrity.
local function check_state()
  local ok, state = pcall(require, "ohmyvim.config.state")
  if not ok then
    report("state", "error", "State module failed to load: " .. tostring(state))
    return
  end

  local s = state.load()
  if s then
    local first_run = s.first_run or false
    local setup_complete = s.setup_complete or false

    if first_run and not setup_complete then
      report("state", "warn", "First-run wizard not yet completed")
    else
      report("state", "ok", "State is healthy")
    end

    if s.version then
      report("state", "ok", string.format("State version: %s", s.version))
    end
  else
    report("state", "error", "State file could not be loaded")
  end
end

--- Run all health checks.
function M.check()
  vim.health.start("oh-my-vim")

  check_nvim_version()
  check_git()
  check_lazy()
  check_config()
  check_state()
  check_theme_cache()
  check_presets()
end

return M

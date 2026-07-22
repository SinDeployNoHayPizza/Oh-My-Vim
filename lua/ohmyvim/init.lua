---@class OhMyVim
--- Bootstrap entry point for oh-my-vim.
--- Loads lazy.nvim, registers commands, and initializes core modules.
--- This is the main require target: require("ohmyvim")
local M = {}

--- oh-my-vim version.
M.version = "0.1.0"

--- Register all built-in language modules.
--- Each require triggers self-registration into the language registry.
local function register_languages()
  local langs = {
    "ohmyvim.languages.typescript",
    "ohmyvim.languages.java",
    "ohmyvim.languages.cpp",
    "ohmyvim.languages.dart",
    "ohmyvim.languages.kotlin",
  }
  for _, mod_name in ipairs(langs) do
    pcall(require, mod_name)
  end
end

--- Register all built-in preset modules.
--- Each require triggers self-registration into the preset registry.
local function register_presets()
  local presets = {
    "ohmyvim.presets.web-dev",
    "ohmyvim.presets.java",
    "ohmyvim.presets.cpp",
    "ohmyvim.presets.mobile",
  }
  for _, mod_name in ipairs(presets) do
    pcall(require, mod_name)
  end
end

--- Activate presets from user config and hook preset config into lazy.nvim lifecycle.
local function activate_presets()
  local config = require("ohmyvim.config")
  local presets_mod = require("ohmyvim.presets")
  local cfg = config.get()

  -- Activate user-configured presets
  if cfg.presets and #cfg.presets > 0 then
    presets_mod.activate(cfg.presets)
  end

  -- Hook preset config into lazy.nvim's lifecycle.
  -- After lazy.nvim finishes loading all plugins, apply preset-specific
  -- configuration to mason, treesitter, conform, and nvim-lint.
  vim.api.nvim_create_autocmd("User", {
    pattern = "LazyDone",
    once = true,
    callback = function()
      presets_mod.apply_config()
    end,
    desc = "Apply oh-my-vim preset configuration after lazy.nvim loads",
  })
end

--- Bootstrap lazy.nvim if not already present.
--- Clones to stdpath('data')/lazy/lazy.nvim and prepends to rtp.
---@return boolean ok True if lazy.nvim was found or bootstrapped
local function bootstrap_lazy()
  local lazypath = vim.fn.stdpath("data") .. "/lazy/lazy.nvim"
  if not vim.loop.fs_stat(lazypath) then
    vim.notify("[oh-my-vim] Bootstrapping lazy.nvim...", vim.log.levels.INFO)
    vim.fn.system({
      "git",
      "clone",
      "--filter=blob:none",
      "https://github.com/folke/lazy.nvim.git",
      "--branch=stable",
      lazypath,
    })
    if vim.v.shell_error ~= 0 then
      vim.notify("[oh-my-vim] Failed to clone lazy.nvim", vim.log.levels.ERROR)
      return false
    end
    vim.notify("[oh-my-vim] lazy.nvim installed successfully", vim.log.levels.INFO)
  end
  vim.opt.rtp:prepend(lazypath)
  return true
end

--- Apply default options from oh-my-vim config.
local function apply_options()
  local config = require("ohmyvim.config")
  local cfg = config.get()
  if cfg.options then
    for key, value in pairs(cfg.options) do
      local ok, err = pcall(function()
        vim.opt[key] = value
      end)
      if not ok then
        vim.notify(
          string.format("[oh-my-vim] Failed to set option '%s': %s", key, err),
          vim.log.levels.WARN
        )
      end
    end
  end
end

--- Apply default keymaps from oh-my-vim config.
local function apply_keymaps()
  local config = require("ohmyvim.config")
  local cfg = config.get()
  if cfg.keymaps then
    for _, km in ipairs(cfg.keymaps) do
      local mode, lhs, rhs, opts = km[1], km[2], km[3], km[4] or {}
      local ok, err = pcall(vim.keymap.set, mode, lhs, rhs, opts)
      if not ok then
        vim.notify(
          string.format("[oh-my-vim] Failed to set keymap '%s' in mode '%s': %s", lhs, mode, err),
          vim.log.levels.WARN
        )
      end
    end
  end
end

--- Apply default autocmds from oh-my-vim config.
local function apply_autocmds()
  local config = require("ohmyvim.config")
  local cfg = config.get()
  if cfg.autocmds then
    for _, ac in ipairs(cfg.autocmds) do
      local ok, err = pcall(function()
        vim.api.nvim_create_autocmd(ac.event, {
          group = vim.api.nvim_create_augroup("OhMyVim", { clear = true }),
          pattern = ac.pattern,
          callback = ac.callback,
          desc = ac.desc,
        })
      end)
      if not ok then
        vim.notify(
          string.format("[oh-my-vim] Failed to create autocmd '%s': %s", ac.desc or "unknown", err),
          vim.log.levels.WARN
        )
      end
    end
  end
end

--- Register oh-my-vim commands.
--- Delegates to the TUI configurator for interactive commands,
--- falls back to CLI for non-interactive ones.
local function register_commands()
  -- The configurator module registers the full :OhMyVim command with
  -- TUI routing (themes, plugins, presets, settings, export, help).
  -- We attempt to load it here; if unavailable, a minimal stub is used.
  local configurator_ok, configurator = pcall(require, "ohmyvim.configurator")

  if configurator_ok then
    configurator.register_command()
    return
  end

  -- Fallback: CLI-only command without TUI configurator
  vim.api.nvim_create_user_command("OhMyVim", function(opts)
    local args = vim.split(opts.args, "%s+")
    local subcmd = args[1]

    if subcmd == "version" or subcmd == "v" then
      vim.notify(
        string.format("[oh-my-vim] Version %s", M.version),
        vim.log.levels.INFO
      )
    elseif subcmd == "config" then
      local config_path = require("ohmyvim.utils.path").config_file()
      vim.notify(
        string.format("[oh-my-vim] Config: %s", config_path),
        vim.log.levels.INFO
      )
    elseif subcmd == "reset" then
      local config = require("ohmyvim.config")
      config.reset()
      vim.notify("[oh-my-vim] Config reset to defaults", vim.log.levels.INFO)
    elseif subcmd == "preset" or subcmd == "p" then
      local presets_mod = require("ohmyvim.presets")
      local preset_arg = args[2]
      local preset_name = args[3]

      if preset_arg == "list" or preset_arg == "ls" then
        local list = presets_mod.list()
        if #list == 0 then
          vim.notify("[oh-my-vim] No presets registered", vim.log.levels.INFO)
        else
          local lines = { "[oh-my-vim] Available presets:" }
          for _, name in ipairs(list) do
            local def = presets_mod.get(name)
            local active = ""
            for _, a in ipairs(presets_mod.get_active()) do
              if a == name then active = " (active)" break end
            end
            table.insert(lines, string.format(
              "  %s%s — %s",
              name,
              active,
              def and def.description or ""
            ))
          end
          vim.notify(table.concat(lines, "\n"), vim.log.levels.INFO)
        end
      elseif preset_arg == "activate" or preset_arg == "a" then
        if not preset_name then
          vim.notify("[oh-my-vim] Usage: :OhMyVim preset activate <name>", vim.log.levels.WARN)
        else
          presets_mod.activate(preset_name)
        end
      elseif preset_arg == "deactivate" or preset_arg == "d" then
        if not preset_name then
          vim.notify("[oh-my-vim] Usage: :OhMyVim preset deactivate <name>", vim.log.levels.WARN)
        else
          presets_mod.deactivate(preset_name)
          vim.notify(string.format("[oh-my-vim] Deactivated preset: %s", preset_name), vim.log.levels.INFO)
        end
      elseif preset_arg == "active" then
        local active = presets_mod.get_active()
        if #active == 0 then
          vim.notify("[oh-my-vim] No active presets", vim.log.levels.INFO)
        else
          vim.notify("[oh-my-vim] Active presets: " .. table.concat(active, ", "), vim.log.levels.INFO)
        end
      else
        vim.notify(
          "[oh-my-vim] Preset commands:\n"
            .. "  :OhMyVim preset list         — List available presets\n"
            .. "  :OhMyVim preset activate <n>  — Activate a preset\n"
            .. "  :OhMyVim preset deactivate <n>— Deactivate a preset\n"
            .. "  :OhMyVim preset active        — Show active presets",
          vim.log.levels.INFO
        )
      end
    elseif subcmd == "help" or subcmd == "" then
      vim.notify(
        "[oh-my-vim] Commands:\n"
          .. "  :OhMyVim              — Open configurator\n"
          .. "  :OhMyVim version      — Show version\n"
          .. "  :OhMyVim config       — Show config path\n"
          .. "  :OhMyVim preset       — Preset management\n"
          .. "  :OhMyVim reset        — Reset config to defaults\n"
          .. "  :OhMyVim themes       — Browse themes\n"
          .. "  :OhMyVim plugins      — Manage plugins\n"
          .. "  :OhMyVim settings     — Edit settings\n"
          .. "  :OhMyVim export       — Export/Import config\n"
          .. "  :OhMyVim help         — Show this help",
        vim.log.levels.INFO
      )
    else
      vim.notify(
        string.format("[oh-my-vim] Unknown command: %s (try :OhMyVim help)", subcmd),
        vim.log.levels.WARN
      )
    end
  end, {
    nargs = "*",
    complete = function()
      return { "version", "config", "preset", "reset", "themes", "plugins", "settings", "export", "help" }
    end,
    desc = "oh-my-vim configuration interface",
  })
end

--- Main setup function. Called from root init.lua.
---@param opts? table Optional overrides
function M.setup(opts)
  opts = opts or {}

  -- Load config (with defaults)
  local config = require("ohmyvim.config")

  -- Register built-in languages and presets (data layer)
  register_languages()
  register_presets()

  -- Apply Neovim options
  apply_options()

  -- Apply keymaps
  apply_keymaps()

  -- Apply autocmds
  apply_autocmds()

  -- Register commands
  register_commands()

  -- Bootstrap lazy.nvim (plugins will be loaded by lazy.nvim)
  if not opts.skip_plugins then
    bootstrap_lazy()
    -- Initialize lazy.nvim with plugin specs
    local plugins_ok, plugins = pcall(require, "ohmyvim.plugins")
    if plugins_ok then
      plugins.setup()
    end
  end

  -- Activate presets from config (hooks into LazyDone for plugin config)
  activate_presets()

  -- Check first-run state
  local state = require("ohmyvim.config.state")
  if state.is_first_run() then
    -- Auto-run the wizard on first launch
    vim.defer_fn(function()
      local wizard_ok, wizard = pcall(require, "ohmyvim.startup.wizard")
      if wizard_ok and wizard.should_run() then
        wizard.run()
      end
    end, 100)
  end

  -- Setup startup screens (dashboard, session management)
  local dashboard_ok, dashboard = pcall(require, "ohmyvim.startup.dashboard")
  if dashboard_ok then
    dashboard.setup_autocmd()
  end

  local sessions_ok, sessions = pcall(require, "ohmyvim.startup.sessions")
  if sessions_ok then
    sessions.setup_autocmd()
  end
end

return M

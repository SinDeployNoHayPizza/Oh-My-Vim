---@class OhMyVim
--- Bootstrap entry point for oh-my-vim.
--- Loads lazy.nvim, registers commands, and initializes core modules.
--- This is the main require target: require("ohmyvim")
local M = {}

--- oh-my-vim version.
M.version = "0.1.0"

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
local function register_commands()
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
    elseif subcmd == "help" or subcmd == "" then
      vim.notify(
        "[oh-my-vim] Commands:\n"
          .. "  :OhMyVim           — Open configurator (when TUI is ready)\n"
          .. "  :OhMyVim version   — Show version\n"
          .. "  :OhMyVim config    — Show config path\n"
          .. "  :OhMyVim reset     — Reset config to defaults\n"
          .. "  :OhMyVim help      — Show this help",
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
      return { "version", "config", "reset", "help" }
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
  end

  -- Check first-run state
  local state = require("ohmyvim.config.state")
  if state.is_first_run() then
    vim.notify(
      "[oh-my-vim] First run detected! Run :OhMyVim to configure.",
      vim.log.levels.INFO
    )
  end
end

return M

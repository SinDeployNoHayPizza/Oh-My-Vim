---@class OhMyVimAfterPlugin
--- Post-load hooks: apply theme, init dashboard, check updates, auto-save.
--- Loaded by Neovim's after/ mechanism after all plugins are initialized.

-- Guard: only run if oh-my-vim is fully loaded
local ok, ohmyvim = pcall(require, "ohmyvim")
if not ok then
  return
end

local notify = require("ohmyvim.utils.notify")

--- Apply the active theme from config/state.
local function apply_theme()
  local ok_config, config = pcall(require, "ohmyvim.config")
  if not ok_config then return end

  local cfg = config.get()
  local theme_name = cfg.theme or "tokyonight"

  local ok_themes, themes = pcall(require, "ohmyvim.themes")
  if ok_themes then
    themes.apply(theme_name)
  end
end

--- Initialize the dashboard on startup.
--- NOTE: VimEnter has already fired by the time this runs (after/plugin).
--- We open directly instead of registering another VimEnter handler.
local function init_dashboard()
  local ok_dashboard, dashboard = pcall(require, "ohmyvim.startup.dashboard")
  if not ok_dashboard then return end

  -- Only show dashboard if no files were opened via CLI args
  local opened_args = vim.fn.argv()
  if #opened_args == 0 then
    dashboard.open()
  end
end

--- Check for updates asynchronously (non-blocking).
local function check_updates_async()
  local ok_update, update = pcall(require, "ohmyvim.update")
  if ok_update then
    -- Use vim.defer_fn to avoid blocking startup
    vim.defer_fn(function()
      update.check()
    end, 5000) -- 5 second delay after startup
  end
end

--- Register update-related commands.
local function register_commands()
  local ok_update, update = pcall(require, "ohmyvim.update")
  if ok_update then
    update.register_command()
  end
end

--- Apply active theme after lazy.nvim finishes.
vim.api.nvim_create_autocmd("User", {
  pattern = "LazyDone",
  once = true,
  callback = function()
    apply_theme()
  end,
  desc = "Apply oh-my-vim theme after lazy.nvim loads",
})

--- Register commands immediately.
register_commands()

--- Dashboard and updates run after VimEnter.
vim.api.nvim_create_autocmd("VimEnter", {
  once = true,
  callback = function()
    init_dashboard()
    check_updates_async()
  end,
  desc = "oh-my-vim post-startup hooks",
})

--- Auto-save session on VimLeavePre (if sessions module is available).
vim.api.nvim_create_autocmd("VimLeavePre", {
  group = vim.api.nvim_create_augroup("OhMyVimAfterSave", { clear = true }),
  callback = function()
    local ok_sessions, sessions = pcall(require, "ohmyvim.startup.sessions")
    if ok_sessions then
      -- Only save if there are listed buffers
      local buflist = vim.api.nvim_list_bufs()
      local has_buffers = false
      for _, bufnr in ipairs(buflist) do
        if vim.api.nvim_buf_is_valid(bufnr) and vim.bo[bufnr].buflisted then
          local bufname = vim.api.nvim_buf_get_name(bufnr)
          if bufname ~= "" then
            has_buffers = true
            break
          end
        end
      end

      if has_buffers then
        sessions.save()
      end
    end
  end,
  desc = "oh-my-vim: auto-save session on leave",
})

---@class OhMyVimDashboard
--- Dashboard with logo, keyboard shortcuts, recent files, and status info.
--- Provides a landing screen when no file is opened.
local notify = require("ohmyvim.utils.notify")
local path = require("ohmyvim.utils.path")

local M = {}

--- oh-my-vim ASCII logo.
local logo = {
  "  ╔══════════════════════════════════════════╗",
  "  ║                                          ║",
  "  ║        ooh-my-vim v%s           ║",
  "  ║    A Neovim distribution for Windows     ║",
  "  ║                                          ║",
  "  ╚══════════════════════════════════════════╝",
}

--- Keyboard shortcut definitions.
local shortcuts = {
  { key = "f", label = "Find File",        action = "Telescope find_files" },
  { key = "r", label = "Recent Files",     action = "Telescope oldfiles" },
  { key = "n", label = "New File",         action = "enew" },
  { key = "s", label = "Session Restore",  action = "lua require('ohmyvim.startup.sessions').open_picker()" },
  { key = "c", label = "Configurator",     action = "OhMyVim" },
  { key = "p", label = "Plugin Manager",   action = "Lazy" },
  { key = "t", label = "Themes",           action = "OhMyVim themes" },
  { key = "q", label = "Quit",             action = "qa" },
}

--- Get the version string.
---@return string
local function get_version()
  local ok, mod = pcall(require, "ohmyvim")
  return ok and mod.version or "0.1.0"
end

--- Get recent files from shada/viminfo.
---@return table[] files List of { name, path }
local function get_recent_files()
  local files = {}
  pcall(function()
    local shada = vim.fn.stdpath("data") .. "/shada/main.shada"
    if not vim.loop.fs_stat(shada) then
      return
    end
    -- Use vim oldfiles as a simpler alternative
    local oldfiles = vim.v.oldfiles or {}
    local seen = {}
    for _, f in ipairs(oldfiles) do
      if #files >= 10 then break end
      if not seen[f] and vim.loop.fs_stat(f) then
        table.insert(files, { name = vim.fn.fnamemodify(f, ":t"), path = f })
        seen[f] = true
      end
    end
  end)
  return files
end

--- Get active preset status text.
---@return string
local function get_preset_status()
  local ok, state = pcall(require, "ohmyvim.config.state")
  if not ok then return "None" end
  local presets = state.get_active_presets()
  if #presets == 0 then return "None" end
  return table.concat(presets, ", ")
end

--- Get active theme name.
---@return string
local function get_theme_status()
  local ok, state = pcall(require, "ohmyvim.config.state")
  if not ok then return "tokyonight" end
  return state.get_active_theme() or "tokyonight"
end

--- Build the dashboard buffer content.
---@return string[] lines
---@return table keymaps Keymaps to apply { key, action }
local function build_dashboard()
  local version = get_version()
  local lines = {}
  local keymaps = {}

  -- Logo
  for _, line in ipairs(logo) do
    table.insert(lines, string.format(line, version))
  end

  table.insert(lines, "")

  -- Keyboard shortcuts
  table.insert(lines, "  Quick Actions:")
  table.insert(lines, "")

  for _, sc in ipairs(shortcuts) do
    local key_display = string.format("[%s]", sc.key)
    table.insert(lines, string.format("    %-6s  %s", key_display, sc.label))
    table.insert(keymaps, { key = sc.key, action = sc.action })
  end

  table.insert(lines, "")

  -- Recent files
  local recent = get_recent_files()
  if #recent > 0 then
    table.insert(lines, "  Recent Files:")
    table.insert(lines, "")
    for _, file in ipairs(recent) do
      local display = string.format("    %s", file.name)
      if #display > 50 then
        display = display:sub(1, 47) .. "..."
      end
      table.insert(lines, display)
    end
    table.insert(lines, "")
  end

  -- Status info
  table.insert(lines, "  Status:")
  table.insert(lines, "")
  table.insert(lines, string.format("    Theme:   %s", get_theme_status()))
  table.insert(lines, string.format("    Presets: %s", get_preset_status()))

  return lines, keymaps
end

--- Open the dashboard in the current window.
function M.open()
  local lines, keymaps = build_dashboard()

  local bufnr = vim.api.nvim_create_buf(false, true)
  vim.api.nvim_buf_set_lines(bufnr, 0, -1, false, lines)
  vim.bo[bufnr].modifiable = false
  vim.bo[bufnr].buftype = "nofile"
  vim.bo[bufnr].bufhidden = "wipe"
  vim.bo[bufnr].filetype = "ohmyvim-dashboard"

  -- Set buffer name
  vim.api.nvim_buf_set_name(bufnr, "oh-my-vim dashboard")

  -- Display in current window
  vim.api.nvim_win_set_buf(0, bufnr)

  -- Apply keymaps
  for _, km in ipairs(keymaps) do
    vim.keymap.set("n", km.key, function()
      if km.action:match("^lua ") then
        vim.cmd(km.action)
      else
        vim.cmd(km.action)
      end
    end, { buffer = bufnr, nowait = true, desc = string.format("oh-my-vim: %s", km.key) })
  end

  -- Close with q
  vim.keymap.set("n", "q", function()
    vim.cmd("bdelete " .. bufnr)
  end, { buffer = bufnr, nowait = true, desc = "oh-my-vim: close dashboard" })

  -- Mouse click support
  vim.keymap.set("n", "<2-LeftMouse>", function()
    local row = vim.api.nvim_win_get_cursor(0)[1]
    local line = lines[row] or ""
    -- Parse the line for a key binding
    local key = line:match("%[(.)%]")
    if key then
      for _, km in ipairs(keymaps) do
        if km.key == key then
          if km.action:match("^lua ") then
            vim.cmd(km.action)
          else
            vim.cmd(km.action)
          end
          break
        end
      end
    end
  end, { buffer = bufnr, nowait = true })

  -- Set cursor to first shortcut line
  vim.api.nvim_win_set_cursor(0, { 10, 0 })
end

--- Setup autocommand to show dashboard when no arguments.
function M.setup_autocmd()
  local group = vim.api.nvim_create_augroup("OhMyVimDashboard", { clear = true })

  vim.api.nvim_create_autocmd("VimEnter", {
    group = group,
    callback = function()
      -- Only show dashboard if no files were opened
      local opened_args = vim.fn.argv()
      if #opened_args == 0 and vim.bo.filetype ~= "ohmyvim-dashboard" then
        M.open()
      end
    end,
    desc = "Show oh-my-vim dashboard on startup",
  })
end

return M

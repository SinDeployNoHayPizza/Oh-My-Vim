---@class OhMyVimUpdate
--- GitHub API version check, update notification, and auto-update.
--- Compares the current oh-my-vim version against the latest GitHub release
--- and offers [U]pdate / [S]kip / [N]ever options.
local notify = require("ohmyvim.utils.notify")
local path = require("ohmyvim.utils.path")

local M = {}

--- GitHub repository for version checks.
M.repo = "oh-my-vim/oh-my-vim"

--- Update check interval in seconds (default: 24 hours).
M.check_interval = 86400

--- State keys for update tracking.
---@type table
local STATE_KEYS = {
  last_check = "update_last_check",
  last_version = "update_last_version",
  skip_until = "update_skip_until",
  never_check = "update_never_check",
}

--- Parse a semver string into a comparable table.
---@param version string Version string like "0.2.0" or "v0.2.0"
---@return table|nil parsed { major, minor, patch } or nil if invalid
function M.parse_version(version)
  if not version or type(version) ~= "string" then
    return nil
  end

  -- Strip leading 'v' or 'V'
  version = version:gsub("^[vV]", "")

  local major, minor, patch = version:match("^(%d+)%.(%d+)%.(%d+)")
  if not major then
    -- Try two-part version (e.g., "1.0")
    major, minor = version:match("^(%d+)%.(%d+)")
    if not major then
      return nil
    end
    patch = 0
  end

  return {
    major = tonumber(major),
    minor = tonumber(minor),
    patch = tonumber(patch),
  }
end

--- Compare two version tables. Returns -1, 0, or 1.
---@param a table First version
---@param b table Second version
---@return number -1 if a < b, 0 if equal, 1 if a > b
function M.compare_version(a, b)
  if a.major ~= b.major then
    return a.major < b.major and -1 or 1
  end
  if a.minor ~= b.minor then
    return a.minor < b.minor and -1 or 1
  end
  if a.patch ~= b.patch then
    return a.patch < b.patch and -1 or 1
  end
  return 0
end

--- Get the current oh-my-vim version.
---@return string version
function M.current_version()
  local ok, ohmyvim = pcall(require, "ohmyvim")
  if ok and ohmyvim.version then
    return ohmyvim.version
  end
  return "0.1.0"
end

--- Fetch the latest release version from GitHub API.
---@return string|nil version Latest version tag, or nil on failure
---@return string|nil error Error message on failure
function M.fetch_latest()
  local url = string.format(
    "https://api.github.com/repos/%s/releases/latest",
    M.repo
  )

  local ok, result = pcall(function()
    -- Use vim.fn.jobstart for async, but for simplicity use synchronous curl
    local tmpfile = os.tmpname() .. ".json"

    local cmd = string.format(
      'curl -sL -o "%s" -H "Accept: application/vnd.github.v3+json" "%s"',
      tmpfile,
      url
    )

    vim.fn.system(cmd)

    local f = io.open(tmpfile, "r")
    if not f then
      return nil, "Failed to read GitHub response"
    end

    local content = f:read("*a")
    f:close()
    os.remove(tmpfile)

    -- Simple JSON tag extraction (no dependency on json module)
    local tag = content:match('"tag_name"%s*:%s*"([^"]*)"')
    if not tag then
      return nil, "No tag_name found in response"
    end

    -- Also extract body for changelog
    local body = content:match('"body"%s*:%s*"([^"]*)"') or ""

    return { tag = tag, body = body }
  end)

  if not ok or not result then
    return nil, tostring(result or "unknown error")
  end

  if result.tag then
    return result.tag, nil
  end

  return nil, result
end

--- Check if enough time has passed since the last check.
---@return boolean should_check
function M.should_check()
  local state = require("ohmyvim.config.state")

  -- Never-check flag
  if state.get(STATE_KEYS.never_check) then
    return false
  end

  -- Skip-until timestamp
  local skip_until = state.get(STATE_KEYS.skip_until)
  if skip_until and os.time() < skip_until then
    return false
  end

  -- Check interval
  local last_check = state.get(STATE_KEYS.last_check) or 0
  return (os.time() - last_check) >= M.check_interval
end

--- Record that a check was performed.
---@param version string|nil Latest version found
function M.record_check(version)
  local state = require("ohmyvim.config.state")
  state.set(STATE_KEYS.last_check, os.time())
  if version then
    state.set(STATE_KEYS.last_version, version)
  end
end

--- Show the update notification with action choices.
---@param current string Current version
---@param latest string Latest available version
---@return string action One of "update", "skip", "never"
function M.show_notification(current, latest)
  local parsed_current = M.parse_version(current)
  local parsed_latest = M.parse_version(latest)

  local is_newer = parsed_current and parsed_latest
    and M.compare_version(parsed_current, parsed_latest) < 0

  if not is_newer then
    return "skip"
  end

  local msg = string.format(
    "oh-my-vim update available: %s -> %s\n"
    .. "  [U] Update now\n"
    .. "  [S] Skip this version\n"
    .. "  [N] Never check for updates",
    current,
    latest
  )

  -- Show notification
  vim.notify("[oh-my-vim] " .. msg, vim.log.levels.INFO)

  -- Use vim.ui.input for choice
  local choice = nil
  vim.ui.input({
    prompt = string.format("Update %s -> %s? [U/S/N]: ", current, latest),
    default = "S",
  }, function(input)
    choice = input
  end)

  -- Wait for input (vim.ui.input is async)
  local timeout = 30000 -- 30 seconds to respond
  local elapsed = 0
  while choice == nil and elapsed < timeout do
    vim.loop.sleep(100)
    elapsed = elapsed + 100
  end

  if choice == nil then
    return "skip"
  end

  choice = choice:lower():sub(1, 1)
  if choice == "u" then
    return "update"
  elseif choice == "n" then
    return "never"
  end
  return "skip"
end

--- Perform the update: git pull + Lazy sync.
---@return boolean success
function M.perform_update()
  notify.info("Updating oh-my-vim...")

  -- Find the git repo root
  local config_dir = vim.fn.stdpath("config")

  -- Check if this is a git repo
  local git_dir = config_dir .. "/.git"
  if not vim.loop.fs_stat(git_dir) then
    notify.error("oh-my-vim is not a git repository. Cannot auto-update.")
    return false
  end

  -- git pull
  notify.info("Pulling latest changes...")
  vim.fn.system({ "git", "-C", config_dir, "pull", "--ff-only" })
  if vim.v.shell_error ~= 0 then
    notify.error("git pull failed. Check for conflicts or run manually.")
    return false
  end

  -- Lazy sync
  notify.info("Syncing plugins...")
  local lazy_ok, lazy = pcall(require, "lazy")
  if lazy_ok then
    lazy.sync({ wait = true })
  else
    notify.warn("lazy.nvim not available — run :Lazy sync manually after restart")
  end

  notify.info("Update complete! Restart Neovim to apply changes.")
  return true
end

--- Main check function. Called from after/plugin/ohmyvim.lua.
--- Runs asynchronously to avoid blocking startup.
function M.check()
  if not M.should_check() then
    return
  end

  local current = M.current_version()

  -- Run fetch in a background job to avoid blocking
  vim.fn.jobstart({
    "curl", "-sL",
    "-H", "Accept: application/vnd.github.v3+json",
    string.format("https://api.github.com/repos/%s/releases/latest", M.repo),
  }, {
    stdout_buffered = true,
    on_stdout = function(_, data)
      if not data or #data == 0 then return end

      local content = table.concat(data, "\n")
      local tag = content:match('"tag_name"%s*:%s*"([^"]*)"')

      if not tag then
        return
      end

      local latest = tag:gsub("^[vV]", "")
      M.record_check(latest)

      local parsed_current = M.parse_version(current)
      local parsed_latest = M.parse_version(latest)

      if parsed_current and parsed_latest
        and M.compare_version(parsed_current, parsed_latest) < 0 then
        -- Show notification in main thread
        vim.schedule(function()
          local action = M.show_notification(current, latest)
          if action == "update" then
            M.perform_update()
          elseif action == "never" then
            local state = require("ohmyvim.config.state")
            state.set(STATE_KEYS.never_check, true)
            notify.info("Update checks disabled. Use :OhMyVim update to re-enable.")
          end
        end)
      end
    end,
    on_stderr = function() end, -- Suppress errors
  })
end

--- Register the :OhMyVim update command.
function M.register_command()
  vim.api.nvim_create_user_command("OhMyVimUpdate", function()
    local current = M.current_version()
    notify.info(string.format("Current version: %s", current))
    notify.info("Checking for updates...")

    local latest, err = M.fetch_latest()
    if not latest then
      notify.warn("Could not check for updates: " .. tostring(err))
      return
    end

    local latest_clean = latest:gsub("^[vV]", "")
    local parsed_current = M.parse_version(current)
    local parsed_latest = M.parse_version(latest_clean)

    if parsed_current and parsed_latest
      and M.compare_version(parsed_current, parsed_latest) < 0 then
      notify.info(string.format("Update available: %s -> %s", current, latest_clean))
      local action = M.show_notification(current, latest_clean)
      if action == "update" then
        M.perform_update()
      end
    else
      notify.info("You are up to date! (" .. current .. ")")
    end
  end, {
    desc = "Check for oh-my-vim updates",
  })

  -- Re-enable update checks
  vim.api.nvim_create_user_command("OhMyVimUpdateEnable", function()
    local state = require("ohmyvim.config.state")
    state.set(STATE_KEYS.never_check, false)
    state.set(STATE_KEYS.skip_until, nil)
    notify.info("Update checks re-enabled")
  end, {
    desc = "Re-enable oh-my-vim update checks",
  })
end

return M

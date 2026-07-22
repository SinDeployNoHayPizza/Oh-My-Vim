---@class OhMyVimNotify
--- Notification wrapper around vim.notify with level-based formatting.
--- Provides consistent notification behavior across the distribution.
local M = {}

--- Format a notification message with an oh-my-vim prefix.
---@param msg string The message body
---@return string formatted
local function format(msg)
  return string.format("[oh-my-vim] %s", msg)
end

--- Show an informational notification.
---@param msg string The message to display
function M.info(msg)
  vim.notify(format(msg), vim.log.levels.INFO)
end

--- Show a warning notification.
---@param msg string The warning message
function M.warn(msg)
  vim.notify(format(msg), vim.log.levels.WARN)
end

--- Show an error notification.
---@param msg string The error message
function M.error(msg)
  vim.notify(format(msg), vim.log.levels.ERROR)
end

--- Show a success notification (displayed as INFO with prefix).
---@param msg string The success message
function M.success(msg)
  vim.notify(format(msg), vim.log.levels.INFO)
end

--- Show a debug notification (only shown if vim.log.level is DEBUG or lower).
---@param msg string The debug message
function M.debug(msg)
  vim.notify(format(msg), vim.log.levels.DEBUG)
end

--- Show a formatted notification with runtime arguments.
---@param level number vim.log.levels.* constant
---@param msg string Format string
---@vararg any Format arguments
function M.log(level, msg, ...)
  local formatted = string.format(msg, ...)
  vim.notify(format(formatted), level)
end

return M

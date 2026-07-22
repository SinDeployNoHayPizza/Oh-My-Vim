---@class OhMyVimSessions
--- Session management: auto-save, session picker, and restore.
--- Sessions are stored in ~/.oh-my-vim/state/sessions/.
local notify = require("ohmyvim.utils.notify")
local path = require("ohmyvim.utils.path")

local M = {}

--- Session directory path.
---@return string
local function sessions_dir()
  return path.join(path.ohmyvim_state_dir(), "sessions")
end

--- Ensure sessions directory exists.
local function ensure_sessions_dir()
  path.ensure_dir(sessions_dir())
end

--- Generate a session name from the current working directory.
---@return string name Sanitized directory name
local function session_name_from_cwd()
  local cwd = vim.fn.getcwd()
  -- Sanitize: replace path separators with underscores
  local name = cwd:gsub("[/\\:%s]+", "_")
  -- Remove leading/trailing underscores
  name = name:gsub("^_+", ""):gsub("_+$", "")
  if name == "" then name = "default" end
  return name
end

--- Get the full path for a session file.
---@param name string Session name
---@return string filepath
local function session_path(name)
  return path.join(sessions_dir(), name .. ".lua")
end

--- Save the current session.
---@param name string|nil Session name (defaults to cwd-based name)
---@return boolean success
function M.save(name)
  ensure_sessions_dir()
  name = name or session_name_from_cwd()

  local filepath = session_path(name)

  -- Collect session data
  local session = {
    name = name,
    saved_at = os.date("%Y-%m-%dT%H:%M:%S"),
    cwd = vim.fn.getcwd(),
    buffers = {},
    cursor_positions = {},
    window_layout = {},
  }

  -- Collect buffer info
  local buflist = vim.api.nvim_list_bufs()
  for _, bufnr in ipairs(buflist) do
    if vim.api.nvim_buf_is_valid(bufnr) and vim.bo[bufnr].buflisted then
      local bufname = vim.api.nvim_buf_get_name(bufnr)
      if bufname ~= "" then
        table.insert(session.buffers, {
          name = bufname,
          filetype = vim.bo[bufnr].filetype,
          modified = vim.bo[bufnr].modified,
        })

        -- Save cursor position for this buffer
        local ok, pos = pcall(vim.api.nvim_buf_get_mark, bufnr, '"')
        if ok and pos then
          session.cursor_positions[bufname] = pos
        end
      end
    end
  end

  -- Save window layout
  local wins = vim.api.nvim_list_wins()
  for _, win in ipairs(wins) do
    if vim.api.nvim_win_is_valid(win) then
      local bufnr = vim.api.nvim_win_get_buf(win)
      local bufname = vim.api.nvim_buf_get_name(bufnr)
      local pos = vim.api.nvim_win_get_cursor(win)
      table.insert(session.window_layout, {
        win = win,
        bufname = bufname,
        cursor = pos,
        width = vim.api.nvim_win_get_width(win),
        height = vim.api.nvim_win_get_height(win),
      })
    end
  end

  -- Serialize session data
  local lines = {
    "-- oh-my-vim session file",
    string.format("-- Saved: %s", session.saved_at),
    string.format("-- CWD: %s", session.cwd),
    "local M = {}",
    "",
    string.format("M.name = %q", session.name),
    string.format("M.saved_at = %q", session.saved_at),
    string.format("M.cwd = %q", session.cwd),
    "",
    "M.buffers = {",
  }

  for _, buf in ipairs(session.buffers) do
    table.insert(lines, string.format(
      '  { name = %q, filetype = %q, modified = %s },',
      buf.name, buf.filetype, tostring(buf.modified)
    ))
  end
  table.insert(lines, "}")

  table.insert(lines, "")
  table.insert(lines, "M.cursor_positions = {")
  for bufname, pos in pairs(session.cursor_positions) do
    table.insert(lines, string.format('  [%q] = { %d, %d },', bufname, pos[1], pos[2]))
  end
  table.insert(lines, "}")

  table.insert(lines, "")
  table.insert(lines, "M.window_layout = {")
  for _, wl in ipairs(session.window_layout) do
    table.insert(lines, string.format(
      '  { bufname = %q, cursor = { %d, %d }, width = %d, height = %d },',
      wl.bufname, wl.cursor[1], wl.cursor[2], wl.width, wl.height
    ))
  end
  table.insert(lines, "}")
  table.insert(lines, "")
  table.insert(lines, "return M")

  local ok, err = pcall(vim.fn.writefile, lines, filepath)
  if not ok then
    notify.error(string.format("Session save failed: %s", err))
    return false
  end

  notify.info(string.format("Session saved: %s", name))
  return true
end

--- Restore a session by name.
---@param name string Session name
---@return boolean success
function M.restore(name)
  local filepath = session_path(name)
  if not path.exists(filepath) then
    notify.error(string.format("Session not found: %s", name))
    return false
  end

  local ok, session = pcall(dofile, filepath)
  if not ok or type(session) ~= "table" then
    notify.error("Invalid session file")
    return false
  end

  -- Change to session's working directory
  if session.cwd and path.exists(session.cwd) then
    vim.cmd("cd " .. vim.fn.fnameescape(session.cwd))
  end

  -- Restore buffers
  if session.buffers then
    for _, buf in ipairs(session.buffers) do
      if buf.name and path.exists(buf.name) then
        local ok = pcall(vim.cmd, "edit " .. vim.fn.fnameescape(buf.name))
        if ok then
          -- Restore cursor position
          if session.cursor_positions and session.cursor_positions[buf.name] then
            local pos = session.cursor_positions[buf.name]
            pcall(vim.api.nvim_win_set_cursor, 0, pos)
          end
        end
      end
    end
  end

  notify.info(string.format("Session restored: %s", name))
  return true
end

--- List available sessions.
---@return table[] sessions List of { name, saved_at, filepath }
function M.list()
  ensure_sessions_dir()
  local sessions = {}
  local dir = sessions_dir()

  local ok, iter = pcall(vim.fs.dir, dir)
  if not ok then
    return sessions
  end

  for fname, ftype in iter do
    if ftype == "file" and fname:match("%.lua$") then
      local name = fname:gsub("%.lua$", "")
      local full_path = session_path(name)

      -- Try to read saved_at from the file
      local saved_at = ""
      pcall(function()
        local f = io.open(full_path, "r")
        if f then
          -- Read first 5 lines to find the Saved: marker
          for _ = 1, 5 do
            local line = f:read("*l")
            if not line then break end
            local match = line:match("Saved: (.+)")
            if match then
              saved_at = match
              break
            end
          end
          f:close()
        end
      end)

      table.insert(sessions, {
        name = name,
        saved_at = saved_at,
        filepath = full_path,
      })
    end
  end

  -- Sort by name
  table.sort(sessions, function(a, b) return a.name < b.name end)
  return sessions
end

--- Delete a session.
---@param name string Session name
---@return boolean success
function M.delete(name)
  local filepath = session_path(name)
  if not path.exists(filepath) then
    notify.warn(string.format("Session not found: %s", name))
    return false
  end

  local ok, err = os.remove(filepath)
  if not ok then
    notify.error(string.format("Failed to delete session: %s", err))
    return false
  end

  notify.info(string.format("Session deleted: %s", name))
  return true
end

--- Open the session picker via Telescope.
function M.open_picker()
  local ok, telescope = pcall(require, "telescope.pickers")
  if not ok then
    -- Fallback: use vim.ui.select
    local sessions = M.list()
    if #sessions == 0 then
      notify.info("No saved sessions")
      return
    end

    vim.ui.select(sessions, {
      prompt = "Select session:",
      format_item = function(item)
        return string.format("%s (saved %s)", item.name, item.saved_at or "unknown")
      end,
    }, function(choice)
      if choice then
        M.restore(choice.name)
      end
    end)
    return
  end

  local finders = require("telescope.finders")
  local actions = require("telescope.actions")
  local action_state = require("telescope.actions.state")
  local conf = require("telescope.config").values

  local sessions = M.list()

  telescope.new({}, {
    prompt_title = "Sessions",
    finder = finders.new_table({
      results = sessions,
      entry_maker = function(entry)
        local display = string.format("%-20s  %s", entry.name, entry.saved_at or "")
        return {
          value = entry,
          display = display,
          ordinal = entry.name,
        }
      end,
    }),
    sorter = conf.generic_sorter({}),
    previewer = require("telescope.previewers").new_buffer_previewer({
      title = "Session Info",
      define_preview = function(self, entry)
        if not entry or not entry.value then return end
        local s = entry.value
        local lines = {
          string.format("Session: %s", s.name),
          string.format("Saved:   %s", s.saved_at or "unknown"),
          string.format("File:    %s", s.filepath),
          "",
          "Actions:",
          "  <CR>    — Restore session",
          "  <C-d>   — Delete session",
          "  <Esc>   — Close",
        }

        -- Try to show buffer info from session file
        pcall(function()
          local session_data = dofile(s.filepath)
          if session_data and session_data.buffers then
            table.insert(lines, "")
            table.insert(lines, string.format("Buffers (%d):", #session_data.buffers))
            for _, buf in ipairs(session_data.buffers) do
              local name = vim.fn.fnamemodify(buf.name, ":t")
              table.insert(lines, string.format("  %s (%s)", name, buf.filetype or "text"))
            end
          end
        end)

        vim.api.nvim_buf_set_lines(self.state.bufnr, 0, -1, false, lines)
        vim.bo[self.state.bufnr].filetype = "markdown"
      end,
    }),
    attach_mappings = function(prompt_bufnr, map)
      -- Restore session
      local function restore_session()
        local selection = action_state.get_selected_entry()
        actions.close(prompt_bufnr)
        if selection and selection.value then
          M.restore(selection.value.name)
        end
      end

      map("i", "<CR>", restore_session)
      map("n", "<CR>", restore_session)

      -- Delete session
      local function delete_session()
        local selection = action_state.get_selected_entry()
        if not selection or not selection.value then return end

        local session_name = selection.value.name
        actions.close(prompt_bufnr)

        vim.ui.input({
          prompt = string.format("Delete session '%s'? (y/N): ", session_name),
        }, function(input)
          if input and input:lower() == "y" then
            M.delete(session_name)
            -- Reopen picker
            M.open_picker()
          end
        end)
      end

      map("i", "<C-d>", delete_session)
      map("n", "<C-d>", delete_session)

      -- Close
      map("i", "<Esc>", function()
        actions.close(prompt_bufnr)
      end)
      map("n", "q", function()
        actions.close(prompt_bufnr)
      end)

      -- Mouse support
      map("n", "<2-LeftMouse>", restore_session)
      map("i", "<2-LeftMouse>", function()
        actions.select_default(prompt_bufnr)
      end)

      return true
    end,
    layout_config = {
      width = 0.5,
      height = 0.4,
      prompt_position = "top",
    },
    sorting_strategy = "ascending",
  }):find()
end

--- Setup autocommands for auto-save on leave.
function M.setup_autocmd()
  local group = vim.api.nvim_create_augroup("OhMyVimSessions", { clear = true })

  -- Auto-save session on VimLeavePre
  vim.api.nvim_create_autocmd("VimLeavePre", {
    group = group,
    callback = function()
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
        M.save()
      end
    end,
    desc = "Auto-save oh-my-vim session on leave",
  })
end

return M

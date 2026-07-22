---@class OhMyVimSettings
--- Settings editor using nui.nvim for complex dialogs.
--- Options editor (tabwidth, relativenumber, etc.), keymaps editor,
--- and real-time preview of changes.
local notify = require("ohmyvim.utils.notify")

local M = {}

--- Nui.nvim availability check.
local function has_nui()
  local ok = pcall(require, "nui.popup")
  return ok
end

--- Common Neovim options that users typically want to configure.
local option_categories = {
  {
    name = "Indentation",
    options = {
      { key = "tabstop",      label = "Tab Width",        default = 4, type = "number" },
      { key = "shiftwidth",   label = "Shift Width",      default = 4, type = "number" },
      { key = "softtabstop",  label = "Soft Tab Stop",    default = 4, type = "number" },
      { key = "expandtab",    label = "Expand Tabs",      default = true, type = "boolean" },
    },
  },
  {
    name = "Display",
    options = {
      { key = "relativenumber", label = "Relative Numbers", default = true, type = "boolean" },
      { key = "number",         label = "Line Numbers",     default = true, type = "boolean" },
      { key = "cursorline",     label = "Cursor Line",      default = true, type = "boolean" },
      { key = "signcolumn",     label = "Sign Column",      default = "yes", type = "string" },
      { key = "termguicolors",  label = "True Color",       default = true, type = "boolean" },
      { key = "wrap",           label = "Line Wrap",        default = false, type = "boolean" },
    },
  },
  {
    name = "Behavior",
    options = {
      { key = "ignorecase",  label = "Ignore Case",     default = true, type = "boolean" },
      { key = "smartcase",   label = "Smart Case",      default = true, type = "boolean" },
      { key = "scrolloff",   label = "Scroll Offset",   default = 8, type = "number" },
      { key = "sidescrolloff", label = "Side Scroll Offset", default = 8, type = "number" },
      { key = "updatetime",  label = "Update Time (ms)", default = 250, type = "number" },
      { key = "undofile",    label = "Persistent Undo",  default = true, type = "boolean" },
    },
  },
  {
    name = "Search",
    options = {
      { key = "hlsearch",    label = "Highlight Search", default = true, type = "boolean" },
      { key = "incsearch",   label = "Incremental Search", default = true, type = "boolean" },
    },
  },
}

--- Get current value of an option.
---@param key string
---@return any
local function get_option_value(key)
  local ok, val = pcall(function()
    return vim.opt[key]:get()
  end)
  return ok and val or nil
end

--- Open the settings editor (nui-based or fallback to Telescope).
function M.open()
  if has_nui() then
    M.open_nui_editor()
  else
    M.open_telescope_fallback()
  end
end

--- nui.nvim-based settings editor with category tabs.
function M.open_nui_editor()
  local Popup = require("nui.popup")
  local Input = require("nui.input")
  local event = require("nui.utils.autocmd").event

  local config = require("ohmyvim.config")
  local current_cfg = config.get()
  local current_cat_idx = 1

  -- Main popup
  local main_popup = Popup({
    enter = true,
    focusable = true,
    border = {
      style = "rounded",
      text = {
        top = " oh-my-vim Settings ",
        top_align = "center",
      },
    },
    position = "50%",
    size = {
      width = "80%",
      height = "70%",
    },
    buf_options = {
      modifiable = true,
      readonly = false,
    },
    mouse = true,
  })

  -- Render the settings content
  local function render()
    local cat = option_categories[current_cat_idx]
    if not cat then return end

    local lines = {
      string.format("  Category: %s  (Tab: next category, q: close)", cat.name),
      string.rep("─", 60),
      "",
    }

    for i, opt in ipairs(cat.options) do
      local current_val = get_option_value(opt.key)
      local config_val = current_cfg.options and current_cfg.options[opt.key]
      local display_val = tostring(current_val or "nil")
      local marker = i == 1 and "▸ " or "  "
      local value_display = opt.type == "boolean"
        and (current_val and "[ON]" or "[OFF]")
        or display_val

      table.insert(lines, string.format(
        "%s%-20s  %-12s  (config: %s)",
        marker, opt.label, value_display,
        config_val ~= nil and tostring(config_val) or "default"
      ))
    end

    table.insert(lines, "")
    table.insert(lines, string.rep("─", 60))
    table.insert(lines, "  <CR>   — Edit selected option")
    table.insert(lines, "  <Tab>  — Next category")
    table.insert(lines, "  <S-Tab>— Previous category")
    table.insert(lines, "  <Esc>  — Close")
    table.insert(lines, "  <C-s>  — Save changes")

    vim.api.nvim_buf_set_lines(main_popup.bufnr, 0, -1, false, lines)
  end

  main_popup:mount()
  render()

  -- Track selected option index
  local selected_idx = 1

  -- Navigate options
  local function move_selection(dir)
    local cat = option_categories[current_cat_idx]
    if not cat then return end
    selected_idx = selected_idx + dir
    if selected_idx < 1 then selected_idx = #cat.options end
    if selected_idx > #cat.options then selected_idx = 1 end
    render()
  end

  -- Switch category
  local function next_category()
    current_cat_idx = current_cat_idx + 1
    if current_cat_idx > #option_categories then current_cat_idx = 1 end
    selected_idx = 1
    render()
  end

  local function prev_category()
    current_cat_idx = current_cat_idx - 1
    if current_cat_idx < 1 then current_cat_idx = #option_categories end
    selected_idx = 1
    render()
  end

  -- Toggle boolean or prompt for number/string
  local function edit_selected()
    local cat = option_categories[current_cat_idx]
    if not cat then return end
    local opt = cat.options[selected_idx]
    if not opt then return end

    if opt.type == "boolean" then
      local current = get_option_value(opt.key)
      local new_val = not current
      pcall(function()
        vim.opt[opt.key] = new_val
      end)
      -- Update config
      local cfg = config.get()
      if not cfg.options then cfg.options = {} end
      cfg.options[opt.key] = new_val
      config.update({ options = cfg.options })
      notify.info(string.format("%s = %s", opt.key, tostring(new_val)))
      render()
    else
      -- Input dialog for number/string
      local current = get_option_value(opt.key)
      local input = Input({
        relative = "win",
        position = "50%",
        size = {
          width = 40,
          height = 1,
        },
        border = {
          style = "rounded",
          text = {
            top = string.format(" %s ", opt.label),
            top_align = "center",
          },
        },
        win_options = {
          winhighlight = "Normal:Normal",
        },
      }, {
        prompt = opt.key .. ": ",
        default_value = tostring(current or ""),
        on_close = function()
          -- Do nothing on close
        end,
        on_submit = function(value)
          local new_val
          if opt.type == "number" then
            new_val = tonumber(value)
            if not new_val then
              notify.warn(string.format("Invalid number: %s", value))
              return
            end
          else
            new_val = value
          end
          pcall(function()
            vim.opt[opt.key] = new_val
          end)
          local cfg = config.get()
          if not cfg.options then cfg.options = {} end
          cfg.options[opt.key] = new_val
          config.update({ options = cfg.options })
          notify.info(string.format("%s = %s", opt.key, tostring(new_val)))
          render()
        end,
        on_change = function()
          -- Live preview on change for number types
        end,
      })
      input:mount()

      -- Close input on Esc
      input:map("n", "<Esc>", function()
        input:unmount()
      end, { noremap = true })
    end
  end

  -- Save all changes
  local function save_changes()
    config.save()
    notify.success("Settings saved")
    main_popup:unmount()
  end

  -- Keymaps on the main popup
  main_popup:map("n", "j", function() move_selection(1) end, { noremap = true })
  main_popup:map("n", "k", function() move_selection(-1) end, { noremap = true })
  main_popup:map("n", "<Tab>", next_category, { noremap = true })
  main_popup:map("n", "<S-Tab>", prev_category, { noremap = true })
  main_popup:map("n", "<CR>", edit_selected, { noremap = true })
  main_popup:map("n", "<C-s>", save_changes, { noremap = true })
  main_popup:map("n", "q", function()
    main_popup:unmount()
  end, { noremap = true })
  main_popup:map("n", "<Esc>", function()
    main_popup:unmount()
  end, { noremap = true })

  -- Close on BufLeave
  main_popup:on(event.BufLeave, function()
    main_popup:unmount()
  end)
end

--- Telescope fallback when nui.nvim is not installed.
function M.open_telescope_fallback()
  local ok, telescope = pcall(require, "telescope.pickers")
  if not ok then
    notify.error("Neither nui.nvim nor telescope.nvim available")
    return
  end

  local finders = require("telescope.finders")
  local actions = require("telescope.actions")
  local action_state = require("telescope.actions.state")
  local conf = require("telescope.config").values
  local config_mod = require("ohmyvim.config")

  -- Flatten all options into a single list
  local flat_options = {}
  for _, cat in ipairs(option_categories) do
    for _, opt in ipairs(cat.options) do
      table.insert(flat_options, {
        category = cat.name,
        key = opt.key,
        label = opt.label,
        type = opt.type,
        default = opt.default,
      })
    end
  end

  telescope.new({}, {
    prompt_title = "Settings",
    finder = finders.new_table({
      results = flat_options,
      entry_maker = function(entry)
        local current = get_option_value(entry.key)
        local display = string.format("%-20s  %-12s  [%s]",
          entry.label,
          entry.type == "boolean" and (current and "ON" or "OFF") or tostring(current or "nil"),
          entry.category
        )
        return {
          value = entry,
          display = display,
          ordinal = entry.label,
        }
      end,
    }),
    sorter = conf.generic_sorter({}),
    attach_mappings = function(prompt_bufnr, map)
      local function toggle_or_edit()
        local selection = action_state.get_selected_entry()
        if not selection or not selection.value then return end

        local opt = selection.value
        if opt.type == "boolean" then
          local current = get_option_value(opt.key)
          local new_val = not current
          pcall(function()
            vim.opt[opt.key] = new_val
          end)
          config_mod.update({ [opt.key] = new_val })
          notify.info(string.format("%s = %s", opt.key, tostring(new_val)))
          actions.close(prompt_bufnr)
          M.open_telescope_fallback()
        else
          actions.close(prompt_bufnr)
          vim.ui.input({
            prompt = string.format("%s (%s): ", opt.label, opt.type),
            default = tostring(get_option_value(opt.key) or ""),
          }, function(value)
            if value then
              local new_val = opt.type == "number" and tonumber(value) or value
              if new_val then
                pcall(function()
                  vim.opt[opt.key] = new_val
                end)
                config_mod.update({ [opt.key] = new_val })
                notify.info(string.format("%s = %s", opt.key, tostring(new_val)))
              end
            end
          end)
        end
      end

      map("i", "<CR>", toggle_or_edit)
      map("n", "<CR>", toggle_or_edit)
      map("n", "q", function()
        actions.close(prompt_bufnr)
      end)
      map("i", "<Esc>", function()
        actions.close(prompt_bufnr)
      end)

      return true
    end,
    layout_config = {
      width = 0.6,
      height = 0.5,
      prompt_position = "top",
    },
    sorting_strategy = "ascending",
  }):find()
end

return M

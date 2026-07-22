---@class OhMyVimDefaults
--- Default Neovim options, keymaps, and autocmds for oh-my-vim.
--- These are applied before any user config or preset overrides.
local M = {}

--- Default Neovim options.
--- Applied via vim.opt — Windows-friendly, modern Neovim defaults.
M.options = {
  -- Indentation
  tabstop = 2,
  shiftwidth = 2,
  softtabstop = 2,
  expandtab = true,
  smartindent = true,
  autoindent = true,

  -- Line numbers
  number = true,
  relativenumber = true,

  -- Search
  ignorecase = true,
  smartcase = true,
  hlsearch = true,
  incsearch = true,

  -- Appearance
  signcolumn = "yes",
  cursorline = true,
  termguicolors = true,
  mouse = "a",
  scrolloff = 8,
  sidescrolloff = 8,
  wrap = false,
  showmode = false, -- Statusline shows mode instead
  splitbelow = true,
  splitright = true,

  -- Completion
  complete = "menu,menuone,noselect",
  pumheight = 10,

  -- Undo
  undofile = true,
  swapfile = false,
  backup = false,
  writebackup = false,

  -- Performance
  updatetime = 250,
  timeoutlen = 300,

  -- Clipboard
  clipboard = "unnamedplus",

  -- Formatting
  fileencoding = "utf-8",
  fileencodings = "utf-8,latin1",
  backspace = "indent,eol,start",

  -- Fold (minimal default — plugins may override)
  foldmethod = "manual",
  foldlevel = 99,

  -- Smooth scrolling
  smoothscroll = true,

  -- Completion menu
  wildmenu = true,
  wildmode = "longest:full,full",
}

--- Default keymaps.
--- Mode, lhs, rhs, opts.
M.keymaps = {
  -- Better window navigation
  { "n", "<C-h>", "<C-w>h", { desc = "Move to left window" } },
  { "n", "<C-j>", "<C-w>j", { desc = "Move to lower window" } },
  { "n", "<C-k>", "<C-w>k", { desc = "Move to upper window" } },
  { "n", "<C-l>", "<C-w>l", { desc = "Move to right window" } },

  -- Resize windows with arrows
  { "n", "<C-Up>", ":resize -2<CR>", { desc = "Decrease window height" } },
  { "n", "<C-Down>", ":resize +2<CR>", { desc = "Increase window height" } },
  { "n", "<C-Left>", ":vertical resize -2<CR>", { desc = "Decrease window width" } },
  { "n", "<C-Right>", ":vertical resize +2<CR>", { desc = "Increase window width" } },

  -- Buffer navigation
  { "n", "<S-l>", ":bnext<CR>", { desc = "Next buffer" } },
  { "n", "<S-h>", ":bprevious<CR>", { desc = "Previous buffer" } },
  { "n", "<leader>bd", ":bdelete<CR>", { desc = "Delete buffer" } },

  -- Move lines in visual mode
  { "v", "J", ":m '>+1<CR>gv=gv", { desc = "Move line down" } },
  { "v", "K", ":m '<-2<CR>gv=gv", { desc = "Move line up" } },

  -- Stay in indent mode
  { "v", "<", "<gv", { desc = "Indent left (stay in visual)" } },
  { "v", ">", ">gv", { desc = "Indent right (stay in visual)" } },

  -- Clear search highlight
  { "n", "<Esc>", ":nohlsearch<CR>", { desc = "Clear search highlight" } },

  -- Better paste (don't yank replaced text)
  { "v", "p", '"_dP', { desc = "Paste without yanking" } },

  -- Save / Quit shortcuts
  { "n", "<leader>w", ":w<CR>", { desc = "Save file" } },
  { "n", "<leader>q", ":q<CR>", { desc = "Quit" } },
  { "n", "<leader>Q", ":qa!<CR>", { desc = "Force quit all" } },

  -- File explorer
  { "n", "<leader>e", ":Explore<CR>", { desc = "Open file explorer" } },
}

--- Default autocommands.
--- Each entry is a table with { event, pattern, callback, desc }.
M.autocmds = {
  -- Highlight on yank
  {
    event = "TextYankPost",
    pattern = "*",
    callback = function()
      vim.highlight.on_yank({ higroup = "IncSearch", timeout = 200 })
    end,
    desc = "Highlight yanked text",
  },

  -- Remove trailing whitespace on save
  {
    event = "BufWritePre",
    pattern = "*",
    callback = function()
      local save = vim.fn.winsaveview()
      vim.fn.execute("%s/\\s\\+$//e")
      vim.fn.winrestview(save)
    end,
    desc = "Remove trailing whitespace on save",
  },

  -- Auto-resize splits when window is resized
  {
    event = "VimResized",
    pattern = "*",
    callback = function()
      vim.cmd("tabdo wincmd =")
    end,
    desc = "Auto-resize splits on window resize",
  },

  -- Restore cursor position
  {
    event = "BufReadPost",
    pattern = "*",
    callback = function()
      local mark = vim.api.nvim_buf_get_mark(0, '"')
      local lcount = vim.api.nvim_buf_line_count(0)
      if mark[1] > 0 and mark[1] <= lcount then
        pcall(vim.api.nvim_win_set_cursor, 0, mark)
      end
    end,
    desc = "Restore cursor to last known position",
  },

  -- Check if file changed externally
  {
    event = "FocusGained",
    pattern = "*",
    callback = function()
      vim.cmd("checktime")
    end,
    desc = "Check for external file changes",
  },

  -- Close certain filetypes with q
  {
    event = "FileType",
    pattern = { "help", "man", "qf", "lspinfo", "checkhealth" },
    callback = function(event)
      vim.bo[event.buf].buflisted = false
      vim.keymap.set("n", "q", "<cmd>close<CR>", { buffer = event.buf, silent = true })
    end,
    desc = "Close help/man/qf with q",
  },
}

return M

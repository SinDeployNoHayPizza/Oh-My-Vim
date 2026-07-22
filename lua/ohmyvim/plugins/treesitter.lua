---@class OhMyVimPlugins.Treesitter
--- Treesitter configuration: syntax highlighting, text objects, incremental selection.
--- Compatible with nvim-treesitter v1.0+ (removed configs module).
local M = {}

local parsers = {
  "bash",
  "c",
  "html",
  "javascript",
  "json",
  "lua",
  "luadoc",
  "markdown",
  "markdown_inline",
  "python",
  "regex",
  "tsx",
  "typescript",
  "vim",
  "vimdoc",
  "yaml",
}

M.specs = {
  -- Treesitter: syntax highlighting, incremental selection
  {
    "nvim-treesitter/nvim-treesitter",
    build = ":TSUpdate",
    event = { "BufReadPost", "BufNewFile" },
    dependencies = {
      "nvim-treesitter/nvim-treesitter-textobjects",
    },
    opts = {
      ensure_installed = parsers,
      auto_install = true,
      highlight = { enable = true },
      indent = { enable = true },
      incremental_selection = {
        enable = true,
        keymaps = {
          init_selection = "<C-space>",
          node_incremental = "<C-space>",
          scope_incremental = false,
          node_decremental = "<BS>",
        },
      },
    },
    config = function(_, opts)
      -- nvim-treesitter v1.0+ removed the configs module.
      -- Use pcall for backwards compatibility.
      local ok, configs = pcall(require, "nvim-treesitter.configs")
      if ok then
        configs.setup(opts)
      else
        -- New API: require("nvim-treesitter").setup + manual autocmds
        local ts_ok, ts = pcall(require, "nvim-treesitter")
        if ts_ok and ts.setup then
          ts.setup({
            ensure_installed = opts.ensure_installed,
            auto_install = opts.auto_install,
          })
        end
        -- Enable highlighting and indent via Neovim built-ins
        vim.api.nvim_create_autocmd("FileType", {
          group = vim.api.nvim_create_augroup("OhMyVimTreesitter", { clear = true }),
          pattern = "*",
          callback = function()
            pcall(vim.treesitter.start)
            pcall(function()
              vim.bo.indentexpr = "v:lua.require'nvim-treesitter'.indentexpr()"
            end)
          end,
          desc = "oh-my-vim: enable treesitter highlight + indent",
        })
      end
    end,
  },

  -- Text objects: function/class selection and movement
  {
    "nvim-treesitter/nvim-treesitter-textobjects",
    event = { "BufReadPost", "BufNewFile" },
    dependencies = {
      "nvim-treesitter/nvim-treesitter",
    },
    opts = {
      select = {
        enable = true,
        lookahead = true,
        keymaps = {
          ["af"] = "@function.outer",
          ["if"] = "@function.inner",
          ["ac"] = "@class.outer",
          ["ic"] = "@class.inner",
        },
      },
      move = {
        enable = true,
        set_jumps = true,
        goto_next_start = {
          ["]f"] = "@function.outer",
          ["]c"] = "@class.outer",
        },
        goto_next_end = {
          ["]F"] = "@function.outer",
          ["]C"] = "@class.outer",
        },
        goto_previous_start = {
          ["[f"] = "@function.outer",
          ["[c"] = "@class.outer",
        },
        goto_previous_end = {
          ["[F"] = "@function.outer",
          ["[C"] = "@class.outer",
        },
      },
      swap = {
        enable = true,
        swap_next = {
          ["<leader>xp"] = "@parameter.inner",
        },
        swap_previous = {
          ["<leader>xP"] = "@parameter.inner",
        },
      },
    },
    config = function(_, opts)
      local ok, textobjects = pcall(require, "nvim-treesitter-textobjects")
      if ok then
        textobjects.setup(opts)
      end
    end,
  },
}

return M

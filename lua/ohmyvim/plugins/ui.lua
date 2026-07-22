---@class OhMyVimPlugins.UI
--- UI plugins: lualine (statusline), bufferline (tabs), which-key, dressing.nvim.
--- All plugins lazy-loaded for minimal startup overhead.
local M = {}

M.specs = {
  -- Lualine: fast statusline
  {
    "nvim-lualine/lualine.nvim",
    event = "VeryLazy",
    dependencies = {
      "nvim-tree/nvim-web-devicons",
    },
    opts = function()
      return {
        options = {
          theme = "auto",
          globalstatus = true,
          component_separators = { left = "", right = "" },
          section_separators = { left = "", right = "" },
          disabled_filetypes = {
            statusline = { "dashboard", "lazy", "alpha" },
          },
          always_divide_middle = true,
        },
        sections = {
          lualine_a = { "mode" },
          lualine_b = { "branch", "diff", "diagnostics" },
          lualine_c = {
            {
              "filename",
              path = 1,
              symbols = { modified = " [+]", readonly = " [-]", unnamed = "[No Name]" },
            },
          },
          lualine_x = { "encoding", "fileformat", "filetype" },
          lualine_y = { "progress" },
          lualine_z = { "location" },
        },
        inactive_sections = {
          lualine_a = {},
          lualine_b = {},
          lualine_c = { { "filename", path = 1 } },
          lualine_x = { "location" },
          lualine_y = {},
          lualine_z = {},
        },
        extensions = { "quickfix", "neo-tree", "trouble" },
      }
    end,
    config = function(_, opts)
      require("lualine").setup(opts)
    end,
  },

  -- Bufferline: buffer tabs at the top
  {
    "akinsho/bufferline.nvim",
    version = "*",
    event = "VeryLazy",
    dependencies = {
      "nvim-tree/nvim-web-devicons",
    },
    opts = {
      options = {
        mode = "buffers",
        themable = true,
        numbers = "none",
        close_command = "bdelete! %d",
        right_mouse_command = "bdelete! %d",
        left_mouse_command = "buffer %d",
        indicator = {
          icon = "",
          style = "icon",
        },
        buffer_close_icon = "",
        modified_icon = "● ",
        close_icon = " ",
        left_trunc_marker = " ",
        right_trunc_marker = " ",
        max_name_length = 18,
        max_prefix_length = 15,
        tab_size = 20,
        diagnostics = "nvim_lsp",
        diagnostics_update_in_insert = false,
        diagnostics_indicator = function(count, level)
          local icon = level:match("error") and "" or ""
          return " " .. icon .. count
        end,
        offsets = {
          {
            filetype = "neo-tree",
            text = "File Explorer",
            text_align = "center",
            separator = true,
          },
        },
        color_icons = true,
        show_buffer_close_icons = true,
        show_close_icon = true,
        show_tab_indicators = true,
        persist_buffer_sort = true,
        separator_style = "slant",
        enforce_regular_tabs = false,
        always_show_bufferline = true,
      },
    },
    config = function(_, opts)
      require("bufferline").setup(opts)
      -- Buffer navigation keymaps
      vim.keymap.set("n", "<S-l>", "<cmd>BufferLineCycleNext<CR>", { desc = "Next buffer" })
      vim.keymap.set("n", "<S-h>", "<cmd>BufferLineCyclePrev<CR>", { desc = "Previous buffer" })
    end,
  },

  -- Which-key: keymap popup hints
  {
    "folke/which-key.nvim",
    event = "VeryLazy",
    opts = {
      plugins = {
        spelling = { enabled = true },
        presets = {
          windows = true,
          nav = true,
          g = true,
        },
      },
      win = {
        border = "rounded",
        padding = { 1, 2 },
      },
      layout = {
        height = { min = 4, max = 25 },
        width = { min = 20, max = 50 },
        spacing = 3,
      },
      show_help = true,
      show_keys = true,
      triggers = {
        { "<leader>", mode = { "n", "v" } },
        { "<cmd>", mode = "n" },
        { '"', mode = { "n", "v" } },
        { "g", mode = { "n", "v" } },
        { "z", mode = { "n", "v" } },
      },
    },
    config = function(_, opts)
      local wk = require("which-key")
      wk.setup(opts)
    end,
  },

  -- Dressing.nvim: better vim.ui.select and vim.ui.input
  {
    "stevearc/dressing.nvim",
    event = "VeryLazy",
    opts = {
      input = {
        enabled = true,
        default_prompt = "Input:",
        win_options = {
          winhighlight = "Normal:Normal",
        },
      },
      select = {
        enabled = true,
        backend = { "telescope", "fzf", "builtin" },
        builtin = {
          win_options = {
            winhighlight = "Normal:Normal",
          },
        },
      },
    },
    config = function(_, opts)
      -- Telescope theme must be resolved at config time (lazy deps loaded)
      local ok, themes = pcall(require, "telescope.themes")
      if ok then
        opts.select = opts.select or {}
        opts.select.telescope = themes.get_dropdown({
          layout_config = {
            width = 0.5,
            height = 0.4,
          },
        })
      end
      require("dressing").setup(opts)
    end,
  },
}

return M

---@class OhMyVimPlugins.Editor
--- Editor enhancement plugins: autopairs, comment, surround, indent-blankline.
--- All plugins lazy-loaded via event/cmd/ft/keys for minimal startup cost.
local M = {}

M.specs = {
  -- Autopairs: auto-insert matching brackets/quotes
  {
    "windwp/nvim-autopairs",
    event = "InsertEnter",
    opts = {
      check_ts = true,
      ts_config = {
        lua = { "string", "source" },
        javascript = { "string", "template_string" },
        java = false,
      },
      fast_wrap = {
        map = "<M-e>",
      },
    },
    config = function(_, opts)
      local autopairs = require("nvim-autopairs")
      autopairs.setup(opts)

      -- Integrate with nvim-cmp/blink.cmp if available
      local ok, cmp_autopairs = pcall(require, "nvim-autopairs.completion.cmp")
      if ok then
        local ok2, cmp = pcall(require, "blink.cmp")
        if ok2 and cmp.event then
          cmp.event:on("confirm_done", cmp_autopairs.on_confirm_done())
        else
          local ok3, cmp2 = pcall(require, "cmp")
          if ok3 then
            cmp2.event:on("confirm_done", cmp_autopairs.on_confirm_done())
          end
        end
      end
    end,
  },

  -- Comment: toggle comments with gcc/gc
  {
    "numToStr/Comment.nvim",
    event = { "BufReadPost", "BufNewFile" },
    dependencies = {
      "JoosepAlviste/nvim-ts-context-commentstring",
    },
    opts = function()
      return {
        pre_hook = function()
          local ok, ts_context = pcall(require, "ts_context_commentstring.integrations.comment_nvim")
          if ok then
            return ts_context.create_pre_hook()
          end
        end,
        post_hook = nil,
      }
    end,
    config = function(_, opts)
      require("Comment").setup(opts)
    end,
  },

  -- Surround: add/change/delete surrounding pairs (ys, ds, cs)
  {
    "kylechui/nvim-surround",
    version = "*",
    event = "VeryLazy",
    opts = {},
    config = function(_, opts)
      require("nvim-surround").setup(opts)
    end,
  },

  -- Indent guides: show indent levels with blank lines
  {
    "lukas-reineke/indent-blankline.nvim",
    main = "ibl",
    event = { "BufReadPost", "BufNewFile" },
    opts = {
      indent = {
        char = "│",
        tab_char = "│",
      },
      scope = {
        enabled = true,
        show_start = true,
        show_end = false,
        highlight = "IblIndent",
      },
      exclude = {
        filetypes = {
          "help",
          "dashboard",
          "lazy",
          "mason",
          "notify",
          "checkhealth",
          "neo-tree",
        },
        buftypes = { "terminal", "quickfix" },
      },
    },
    config = function(_, opts)
      local ibl = require("ibl")
      ibl.setup(opts)
    end,
  },
}

return M

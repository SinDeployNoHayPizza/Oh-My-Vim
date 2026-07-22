---@class OhMyVimPlugins.Completion
--- Completion engine: blink.cmp with LSP, snippet, and buffer sources.
--- blink.cmp is used as the primary engine (faster than nvim-cmp).
local M = {}

M.specs = {
  -- blink.cmp: fast autocompletion
  {
    "saghen/blink.cmp",
    event = { "InsertEnter", "CmdlineEnter" },
    dependencies = {
      -- Snippet engine
      {
        "L3MON4D3/LuaSnip",
        build = "make install_jsregexp",
        dependencies = {
          "rafamadriz/friendly-snippets",
        },
        config = function()
          local luasnip = require("luasnip")
          luasnip.config.setup({
            history = true,
            updateevents = "TextChanged,TextChangedI",
          })
          -- Load VSCode-style snippets from friendly-snippets
          require("luasnip.loaders.from_vscode").lazy_load()
        end,
      },
      -- LSP completion source
      "hrsh7th/cmp-nvim-lsp",
      -- Buffer words source
      "hrsh7th/cmp-buffer",
      -- Path completion
      "hrsh7th/cmp-path",
      -- Snippet completion
      "saadparwaiz1/cmp_luasnip",
    },
    opts = {
      snippets = {
        expand = function(snippet)
          require("luasnip").lsp_expand(snippet)
        end,
      },
      sources = {
        { name = "lazydev", group_index = 1 },
        { name = "nvim_lsp", group_index = 1 },
        { name = "luasnip", group_index = 2 },
        { name = "path", group_index = 2 },
        { name = "buffer", group_index = 3, keyword_length = 3 },
      },
      keymap = {
        preset = "super-tab",
        ["<C-space>"] = { "show", "show_documentation", "hide_documentation" },
        ["<C-e>"] = { "hide", "fallback" },
        ["<Tab>"] = {
          function(cmp)
            if cmp.snippet_active() then
              return cmp.accept()
            else
              return cmp.select_and_accept()
            end
          end,
          "snippet_forward",
          "fallback",
        },
        ["<S-Tab>"] = { "snippet_backward", "fallback" },
        ["<C-p>"] = { "select_prev", "fallback" },
        ["<C-n>"] = { "select_next", "fallback" },
        ["<C-u>"] = { "scroll_documentation_up", "fallback" },
        ["<C-d>"] = { "scroll_documentation_down", "fallback" },
      },
      appearance = {
        use_nvim_cmp_as_default = true,
        nerd_font_variant = "mono",
      },
      completion = {
        accept = {
          auto_brackets = { enabled = true },
        },
        list = {
          selection = "auto",
        },
        documentation = {
          auto_show = true,
          auto_show_delay_ms = 200,
          window = {
            border = "rounded",
            winhighlight = "Normal:Normal,FloatBorder:FloatBorder",
          },
        },
        ghost_text = {
          enabled = true,
        },
      },
      signature = {
        enabled = true,
        window = {
          border = "rounded",
          winhighlight = "Normal:Normal,FloatBorder:FloatBorder",
        },
      },
    },
    config = function(_, opts)
      local blink = require("blink.cmp")
      blink.setup(opts)
    end,
  },
}

return M

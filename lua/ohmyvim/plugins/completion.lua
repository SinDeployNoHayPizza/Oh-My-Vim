---@class OhMyVimPlugins.Completion
--- Completion engine: blink.cmp with LSP, snippet, and buffer sources.
--- blink.cmp is used as the primary engine (faster than nvim-cmp).
local M = {}

M.specs = {
  -- blink.cmp: fast autocompletion (pinned to v1 for Neovim 0.11 compat)
  {
    "saghen/blink.cmp",
    event = { "InsertEnter", "CmdlineEnter" },
    version = "v1.*",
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
      -- Note: blink.cmp has built-in LSP, buffer, and path sources.
      -- No cmp-* plugins needed.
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
          selection = { preselect = true, auto_insert = false },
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

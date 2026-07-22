---@class OhMyVimPlugins.LSP
--- LSP base configuration: mason, mason-lspconfig, lspconfig, conform, nvim-lint.
--- Mason manages tool installation; lspconfig provides server configs.
--- Conform handles formatting; nvim-lint handles linting.
local M = {}

M.specs = {
  -- Mason: portable package manager for LSP servers, DAP, linters, formatters
  {
    "williamboman/mason.nvim",
    cmd = "Mason",
    event = { "BufReadPre", "BufNewFile" },
    keys = {
      { "<leader>cm", "<cmd>Mason<CR>", desc = "Mason" },
    },
    opts = {
      ui = {
        border = "rounded",
        icons = {
          package_installed = "✓",
          package_pending = "➜",
          package_uninstalled = "✗",
        },
      },
      ensure_installed = {},
    },
    config = function(_, opts)
      require("mason").setup(opts)
    end,
  },

  -- mason-lspconfig: bridge between mason and lspconfig
  {
    "williamboman/mason-lspconfig.nvim",
    dependencies = {
      "williamboman/mason.nvim",
      "neovim/nvim-lspconfig",
    },
    event = { "BufReadPre", "BufNewFile" },
    opts = {
      automatic_installation = true,
      ensure_installed = {},
    },
    config = function(_, opts)
      require("mason-lspconfig").setup(opts)
    end,
  },

  -- nvim-lspconfig: core LSP configuration
  {
    "neovim/nvim-lspconfig",
    event = { "BufReadPre", "BufNewFile" },
    dependencies = {
      "williamboman/mason-lspconfig.nvim",
    },
    config = function()
      -- Global LSP keymaps (applied when any LSP attaches)
      local map = function(keys, func, desc)
        vim.keymap.set("n", keys, func, { buffer = true, desc = "LSP: " .. desc })
      end

      -- Navigation
      map("gd", vim.lsp.buf.definition, "Go to definition")
      map("gD", vim.lsp.buf.declaration, "Go to declaration")
      map("gi", vim.lsp.buf.implementation, "Go to implementation")
      map("gr", vim.lsp.buf.references, "References")
      map("gR", vim.lsp.buf.rename, "Rename symbol")

      -- Information
      map("K", vim.lsp.buf.hover, "Hover documentation")
      map("<leader>ck", vim.lsp.buf.signature_help, "Signature help")
      vim.keymap.set("i", "<C-k>", vim.lsp.buf.signature_help, { buffer = true, desc = "LSP: Signature help" })

      -- Actions
      map("<leader>ca", vim.lsp.buf.code_action, "Code action")
      map("<leader>cf", function() vim.lsp.buf.format({ async = true }) end, "Format buffer")

      -- Diagnostics
      map("[d", vim.diagnostic.goto_prev, "Previous diagnostic")
      map("]d", vim.diagnostic.goto_next, "Next diagnostic")
      map("<leader>cd", vim.diagnostic.open_float, "Line diagnostics")
      map("<leader>cq", vim.diagnostic.setloclist, "Diagnostics to loclist")

      -- Diagnostic configuration
      vim.diagnostic.config({
        virtual_text = { prefix = "●" },
        signs = true,
        underline = true,
        update_in_insert = false,
        severity_sort = true,
        float = {
          border = "rounded",
          source = "always",
          header = "",
          prefix = "",
        },
      })

      -- Diagnostic signs
      local signs = { Error = "", Warn = "", Hint = "", Info = "" }
      for type, icon in pairs(signs) do
        local hl = "DiagnosticSign" .. type
        vim.fn.sign_define(hl, { text = icon, texthl = hl, numhl = "" })
      end

      -- On-attach handler for per-buffer LSP setup
      vim.api.nvim_create_autocmd("LspAttach", {
        group = vim.api.nvim_create_augroup("OhMyVimLsp", { clear = true }),
        callback = function(args)
          local bufnr = args.buf
          -- Enable completion if nvim-cmp or blink.cmp is available
          local ok_cmp, _ = pcall(require, "blink.cmp")
          if not ok_cmp then
            pcall(function()
              vim.bo[bufnr].omnifunc = "v:lua.vim.lsp.omnifunc"
            end)
          end
        end,
      })
    end,
  },

  -- Conform: formatter
  {
    "stevearc/conform.nvim",
    event = { "BufWritePre" },
    cmd = { "ConformInfo" },
    keys = {
      { "<leader>cf", function() require("conform").format({ async = true }) end, desc = "Format buffer" },
    },
    opts = {
      formatters_by_ft = {
        lua = { "stylua" },
        javascript = { "prettier" },
        typescript = { "prettier" },
        javascriptreact = { "prettier" },
        typescriptreact = { "prettier" },
        html = { "prettier" },
        css = { "prettier" },
        json = { "prettier" },
        markdown = { "prettier" },
        yaml = { "prettier" },
        python = { "black" },
        go = { "gofumpt" },
        rust = { "rustfmt" },
        java = { "google-java-format" },
        sh = { "shfmt" },
      },
      format_on_save = {
        timeout_ms = 500,
        lsp_fallback = true,
      },
    },
    config = function(_, opts)
      require("conform").setup(opts)
    end,
  },

  -- nvim-lint: linter
  {
    "mfussenegger/nvim-lint",
    event = { "BufReadPre", "BufNewFile" },
    config = function()
      local lint = require("lint")

      lint.linters_by_ft = {
        javascript = { "eslint" },
        typescript = { "eslint" },
        javascriptreact = { "eslint" },
        typescriptreact = { "eslint" },
        python = { "ruff" },
        go = { "golangci-lint" },
        java = { "checkstyle" },
      }

      -- Auto-lint on relevant events
      vim.api.nvim_create_autocmd({ "BufEnter", "BufWritePost", "InsertLeave" }, {
        group = vim.api.nvim_create_augroup("OhMyVimLint", { clear = true }),
        callback = function()
          lint.try_lint()
        end,
      })
    end,
  },
}

return M

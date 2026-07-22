---@class OhMyVimLanguage.Kotlin
--- Kotlin language support.
--- LSP: kotlin-language-server, DAP: kotlin-debug-adapter, Formatter: ktfmt.
local languages = require("ohmyvim.languages")

---@type table
local M = {}

M.name = "kotlin"

---@type table LSP server configuration for lspconfig
M.lsp = {
  server = "kotlin_language_server",
  opts = {},
}

---@type table DAP adapter configuration
M.dap = {
  adapter = {
    type = "server",
    port = "${port}",
    executable = {
      command = "kotlin-debug-adapter",
      args = { "${port}" },
    },
  },
  configurations = {
    {
      type = "kotlin",
      request = "launch",
      name = "Launch Kotlin",
      projectRoot = "${workspaceFolder}",
      mainClass = function()
        return vim.fn.input("Main class: ")
      end,
    },
  },
}

---@type table Formatter configuration (conform.nvim)
M.formatter = {
  formatters_by_ft = {
    kotlin = { "ktfmt" },
  },
}

---@type table Linter configuration (nvim-lint)
M.linter = {}

---@type string[] Treesitter parsers to install
M.treesitter = { "kotlin" }

---@type table[] Language-specific keymaps: { mode, lhs, rhs, opts }
M.keymaps = {
  { "n", "<leader>rn", vim.lsp.buf.rename, { desc = "Rename symbol" } },
  { "n", "<leader>ca", vim.lsp.buf.code_action, { desc = "Code action" } },
  { "n", "gd", vim.lsp.buf.definition, { desc = "Go to definition" } },
  { "n", "K", vim.lsp.buf.hover, { desc = "Hover documentation" } },
  { "n", "<leader>oi", function()
    vim.lsp.buf.code_action({
      filter = function(action)
        return action.title:lower():find("organize") ~= nil
      end,
      apply = true,
    })
  end, { desc = "Organize imports" } },
}

languages.register(M)

return M

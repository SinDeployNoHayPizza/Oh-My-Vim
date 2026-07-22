---@class OhMyVimLanguage.TypeScript
--- TypeScript/JavaScript language support.
--- LSP: ts_ls, DAP: node-debug-adapter, Formatter: prettier, Linter: eslint.
local languages = require("ohmyvim.languages")

---@type table
local M = {}

M.name = "typescript"

---@type table LSP server configuration for lspconfig
M.lsp = {
  server = "ts_ls",
  opts = {},
}

---@type table DAP adapter configuration
M.dap = {
  adapter = {
    type = "server",
    port = "${port}",
    executable = {
      command = "node",
      args = {
        vim.fn.stdpath("data")
          .. "/mason/packages/node-debug-3/extension/dist/debugHost.js",
        "spawn",
        "${port}",
      },
    },
  },
  configurations = {
    {
      type = "node2",
      name = "Launch Node",
      request = "launch",
      program = "${file}",
      cwd = vim.fn.getcwd(),
      sourceMaps = true,
      protocol = "inspector",
      console = "integratedTerminal",
    },
    {
      type = "node2",
      name = "Attach to Process",
      request = "attach",
      port = 9229,
      sourceMaps = true,
      outFiles = { "${workspaceFolder}/dist/**/*.js" },
    },
  },
}

---@type table Formatter configuration (conform.nvim)
M.formatter = {
  formatters_by_ft = {
    javascript = { "prettier" },
    typescript = { "prettier" },
    javascriptreact = { "prettier" },
    typescriptreact = { "prettier" },
  },
}

---@type table Linter configuration (nvim-lint)
M.linter = {
  linters_by_ft = {
    javascript = { "eslint" },
    typescript = { "eslint" },
    javascriptreact = { "eslint" },
    typescriptreact = { "eslint" },
  },
}

---@type string[] Treesitter parsers to install
M.treesitter = { "typescript", "tsx", "javascript", "jsdoc" }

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

---@class OhMyVimLanguage.Cpp
--- C/C++ language support.
--- LSP: clangd, DAP: codelldb, Formatter: clang-format.
local languages = require("ohmyvim.languages")

---@type table
local M = {}

M.name = "cpp"

---@type table LSP server configuration for lspconfig
M.lsp = {
  server = "clangd",
  opts = {
    cmd = {
      "clangd",
      "--background-index",
      "--clang-tidy",
      "--completion-style=detailed",
      "--header-insertion=iwyu",
      "--cross-file-rename",
    },
    filetypes = { "c", "cpp", "objc", "objcpp", "cuda" },
  },
}

---@type table DAP adapter configuration
M.dap = {
  adapter = {
    type = "server",
    port = "${port}",
    executable = {
      command = vim.fn.stdpath("data")
        .. "/mason/packages/codelldb/extension/adapter/codelldb",
      args = { "--port", "${port}" },
    },
  },
  configurations = {
    {
      name = "Launch",
      type = "codelldb",
      request = "launch",
      program = function()
        return vim.fn.input("Path to executable: ", vim.fn.getcwd() .. "/", "file")
      end,
      cwd = "${workspaceFolder}",
      stopOnEntry = false,
    },
    {
      name = "Attach",
      type = "codelldb",
      request = "attach",
      pid = "${pid}",
      cwd = "${workspaceFolder}",
    },
  },
}

---@type table Formatter configuration (conform.nvim)
M.formatter = {
  formatters_by_ft = {
    c = { "clang-format" },
    cpp = { "clang-format" },
    objc = { "clang-format" },
  },
}

---@type table Linter configuration (nvim-lint)
M.linter = {}

---@type string[] Treesitter parsers to install
M.treesitter = { "cpp", "c" }

---@type table[] Language-specific keymaps: { mode, lhs, rhs, opts }
M.keymaps = {
  { "n", "<leader>rn", vim.lsp.buf.rename, { desc = "Rename symbol" } },
  { "n", "<leader>ca", vim.lsp.buf.code_action, { desc = "Code action" } },
  { "n", "gd", vim.lsp.buf.definition, { desc = "Go to definition" } },
  { "n", "K", vim.lsp.buf.hover, { desc = "Hover documentation" } },
  { "n", "<leader>gh", function()
    vim.lsp.buf.code_action({
      filter = function(action)
        return action.title:lower():find("switch") ~= nil
            or action.title:lower():find("header") ~= nil
      end,
      apply = true,
    })
  end, { desc = "Switch header/source" } },
}

languages.register(M)

return M

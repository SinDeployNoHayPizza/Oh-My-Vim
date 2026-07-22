---@class OhMyVimLanguage.Dart
--- Dart/Flutter language support.
--- LSP: dartls, DAP: dart-debug-adapter, Formatter: dart format.
local languages = require("ohmyvim.languages")

---@type table
local M = {}

M.name = "dart"

---@type table LSP server configuration for lspconfig
M.lsp = {
  server = "dartls",
  opts = {
    cmd = { "dart", "language-server", "--lsp" },
    filetypes = { "dart" },
    settings = {
      dart = {
        completeFunctionCalls = true,
        enableSnippets = true,
        analysisExcludedFolders = {
          vim.fn.expand("$HOME/.pub-cache"),
          vim.fn.expand("$HOME/fvm"),
        },
        updateImportsOnRename = true,
      },
    },
  },
}

---@type table DAP adapter configuration
M.dap = {
  adapter = {
    type = "executable",
    command = "dart-debug-adapter",
    args = { "dart", "debug_adapter" },
  },
  configurations = {
    {
      type = "dart",
      request = "launch",
      name = "Launch Dart",
      dartSdkPath = vim.fn.exepath("dart"),
      program = "${workspaceFolder}/lib/main.dart",
      cwd = "${workspaceFolder}",
    },
    {
      type = "dart",
      request = "launch",
      name = "Launch Flutter",
      flutterSdkPath = vim.fn.exepath("flutter"),
      program = "${workspaceFolder}/lib/main.dart",
      cwd = "${workspaceFolder}",
    },
  },
}

---@type table Formatter configuration (conform.nvim)
M.formatter = {
  formatters_by_ft = {
    dart = { "dart_format" },
  },
}

---@type table Linter configuration (nvim-lint)
M.linter = {}

---@type string[] Treesitter parsers to install
M.treesitter = { "dart" }

---@type table[] Language-specific keymaps: { mode, lhs, rhs, opts }
M.keymaps = {
  { "n", "<leader>rn", vim.lsp.buf.rename, { desc = "Rename symbol" } },
  { "n", "<leader>ca", vim.lsp.buf.code_action, { desc = "Code action" } },
  { "n", "gd", vim.lsp.buf.definition, { desc = "Go to definition" } },
  { "n", "K", vim.lsp.buf.hover, { desc = "Hover documentation" } },
  { "n", "<leader>fr", function()
    vim.fn.system("flutter run")
  end, { desc = "Flutter run" } },
}

languages.register(M)

return M

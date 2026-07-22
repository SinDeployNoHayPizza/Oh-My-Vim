---@class OhMyVimPreset.WebDev
--- Web Development preset: TypeScript, JavaScript, React, Vue, Node.js.
--- Activates the TypeScript language and web-oriented formatters/linters.
local presets = require("ohmyvim.presets")

---@type table
local M = {}

M.name = "web-dev"
M.description = "TypeScript, JavaScript, React, Vue, Node.js"
M.icon = " "

---@type string[] Plugin short names required by this preset
M.plugins = {
  "nvim-lspconfig",
  "nvim-treesitter",
  "conform.nvim",
  "nvim-lint",
  "mason.nvim",
}

---@type string[] Language module names to activate
M.languages = { "typescript" }

---@type string[] Extra treesitter parsers (beyond language defaults)
M.treesitter = {
  "typescript",
  "tsx",
  "javascript",
  "html",
  "css",
  "json",
  "lua",
}

---@type string[] Mason tools to ensure installed
M.formatters = { "prettier" }
M.linters = { "eslint" }

---@type table[] Preset-level keymaps: { mode, lhs, rhs, opts }
M.keymaps = {
  { "n", "<leader>ft", "<cmd>Telescope lsp_document_symbols<CR>", { desc = "Document symbols" } },
  { "n", "<leader>fr", "<cmd>Telescope lsp_references<CR>", { desc = "References" } },
}

presets.register(M)

return M

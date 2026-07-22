---@class OhMyVimPreset.Mobile
--- Mobile preset: Dart/Flutter, Kotlin/Android.
--- Activates both Dart and Kotlin languages for mobile development.
local presets = require("ohmyvim.presets")

---@type table
local M = {}

M.name = "mobile"
M.description = "Dart/Flutter, Kotlin/Android"
M.icon = "📱"

---@type string[] Plugin short names required by this preset
M.plugins = {
  "nvim-lspconfig",
  "nvim-treesitter",
  "conform.nvim",
  "nvim-lint",
  "mason.nvim",
}

---@type string[] Language module names to activate
M.languages = { "dart", "kotlin" }

---@type string[] Extra treesitter parsers (beyond language defaults)
M.treesitter = { "dart", "kotlin", "lua" }

---@type string[] Mason tools to ensure installed
M.formatters = { "dart_format", "ktfmt" }
M.linters = {}

---@type table[] Preset-level keymaps: { mode, lhs, rhs, opts }
M.keymaps = {
  { "n", "<leader>fr", function()
    vim.fn.system("flutter run")
  end, { desc = "Flutter run" } },
}

presets.register(M)

return M

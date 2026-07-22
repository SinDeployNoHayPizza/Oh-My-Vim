---@class OhMyVimPreset.Cpp
--- C++ preset: C++, C, CMake, debugging.
--- Activates the Cpp language with header/source switching.
local presets = require("ohmyvim.presets")

---@type table
local M = {}

M.name = "cpp"
M.description = "C++, C, CMake, debugging"
M.icon = "⚙️"

---@type string[] Plugin short names required by this preset
M.plugins = {
  "nvim-lspconfig",
  "nvim-treesitter",
  "conform.nvim",
  "nvim-lint",
  "mason.nvim",
}

---@type string[] Language module names to activate
M.languages = { "cpp" }

---@type string[] Extra treesitter parsers (beyond language defaults)
M.treesitter = { "cpp", "c", "cmake", "lua" }

---@type string[] Mason tools to ensure installed
M.formatters = { "clang-format" }
M.linters = {}

---@type table[] Preset-level keymaps: { mode, lhs, rhs, opts }
M.keymaps = {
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

presets.register(M)

return M

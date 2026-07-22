---@class OhMyVimPreset.Java
--- Java preset: Java, Spring Boot, Maven/Gradle.
--- Activates the Java language with organize-imports support.
local presets = require("ohmyvim.presets")

---@type table
local M = {}

M.name = "java"
M.description = "Java, Spring Boot, Maven/Gradle"
M.icon = "☕"

---@type string[] Plugin short names required by this preset
M.plugins = {
  "nvim-lspconfig",
  "nvim-treesitter",
  "conform.nvim",
  "nvim-lint",
  "mason.nvim",
}

---@type string[] Language module names to activate
M.languages = { "java" }

---@type string[] Extra treesitter parsers (beyond language defaults)
M.treesitter = { "java", "lua" }

---@type string[] Mason tools to ensure installed
M.formatters = { "checkstyle" }
M.linters = { "checkstyle" }

---@type table[] Preset-level keymaps: { mode, lhs, rhs, opts }
M.keymaps = {
  { "n", "<leader>jo", function()
    vim.lsp.buf.code_action({
      filter = function(action)
        return action.title:lower():find("organize") ~= nil
      end,
      apply = true,
    })
  end, { desc = "Organize imports" } },
}

presets.register(M)

return M

---@class OhMyVimLanguage.Java
--- Java language support.
--- LSP: jdtls, DAP: java-debug-adapter, Formatter: checkstyle.
local languages = require("ohmyvim.languages")

---@type table
local M = {}

M.name = "java"

---@type table LSP server configuration for lspconfig
M.lsp = {
  server = "jdtls",
  opts = {
    cmd = {
      "jdtls",
      "-Declipse.application=org.eclipse.jdt.ls.core.id1",
      "-Dosgi.bundles.defaultStartLevel=4",
      "-Declipse.product=org.eclipse.jdt.ls.core.product",
      "-Dlog.protocol=true",
      "-Dlog.level=ALL",
      "-Xms1g",
      "-Xmx2g",
      "--add-modules=ALL-SYSTEM",
      "--add-opens", "java.base/java.util=ALL-UNNAMED",
      "--add-opens", "java.base/java.lang=ALL-UNNAMED",
    },
    root_dir = require("lspconfig.util").root_pattern(
      ".git",
      "build.gradle",
      "build.gradle.kts",
      "pom.xml",
      "settings.gradle",
      "settings.gradle.kts"
    ),
  },
}

---@type table DAP adapter configuration
M.dap = {
  adapter = {
    type = "server",
    port = "${port}",
    executable = {
      command = "java-debug-adapter",
      args = { "${port}" },
    },
  },
  configurations = {
    {
      type = "java",
      name = "Debug (Attach)",
      request = "attach",
      hostName = "127.0.0.1",
      port = 5005,
    },
  },
}

---@type table Formatter configuration (conform.nvim)
M.formatter = {
  formatters_by_ft = {
    java = { "checkstyle" },
  },
}

---@type table Linter configuration (nvim-lint)
M.linter = {
  linters_by_ft = {
    java = { "checkstyle" },
  },
}

---@type string[] Treesitter parsers to install
M.treesitter = { "java" }

---@type table[] Language-specific keymaps: { mode, lhs, rhs, opts }
M.keymaps = {
  { "n", "<leader>rn", vim.lsp.buf.rename, { desc = "Rename symbol" } },
  { "n", "<leader>ca", vim.lsp.buf.code_action, { desc = "Code action" } },
  { "n", "gd", vim.lsp.buf.definition, { desc = "Go to definition" } },
  { "n", "K", vim.lsp.buf.hover, { desc = "Hover documentation" } },
  { "n", "<leader>jo", function()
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

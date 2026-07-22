--- oh-my-vim root configuration
--- Entry point for the Neovim distribution.
--- Loads the core ohmyvim module and triggers setup.

-- Add lua/ to runtime path so require("ohmyvim") works
local config_dir = vim.fn.stdpath("config")
if not vim.tbl_contains(vim.opt.rtp:get(), config_dir) then
  vim.opt.rtp:prepend(config_dir)
end

-- Bootstrap and initialize oh-my-vim
local ok, ohmyvim = pcall(require, "ohmyvim")
if ok then
  ohmyvim.setup()
else
  vim.notify(
    string.format("[oh-my-vim] Failed to load: %s", tostring(ohmyvim)),
    vim.log.levels.ERROR
  )
end

---@class OhMyVimPresets
--- Preset manager: activate, merge (last-activated-wins), resolve plugins,
--- composability rules. Presets compose language definitions into workflow bundles
--- and dynamically configure mason, treesitter, conform, and nvim-lint.
local languages = require("ohmyvim.languages")
local notify = require("ohmyvim.utils.notify")
local state = require("ohmyvim.config.state")

local M = {}

---@type table<string, table>
local _registry = {}

---@type string[]
local _active = {}

--- Register a preset definition.
--- Called by each preset module (e.g., require("ohmyvim.presets.web-dev")).
---@param preset table Preset definition table
function M.register(preset)
  if not preset or not preset.name then
    notify.warn("Preset registration failed: missing name")
    return
  end
  _registry[preset.name] = preset
end

--- Get a preset definition by name.
---@param name string Preset name
---@return table|nil preset
function M.get(name)
  return _registry[name]
end

--- Get all registered preset names.
---@return string[] names
function M.list()
  local names = {}
  for name in pairs(_registry) do
    table.insert(names, name)
  end
  table.sort(names)
  return names
end

--- Get all registered preset definitions.
---@return table[] presets
function M.all()
  local presets = {}
  for _, preset in pairs(_registry) do
    table.insert(presets, preset)
  end
  return presets
end

--- Resolve all plugins needed across active presets.
--- Deduplicates by plugin name or short URL.
---@param preset_names string[] List of preset names
---@return string[] plugin_names Unique plugin short names
function M.resolve_plugins(preset_names)
  local seen = {}
  local plugins = {}

  for _, name in ipairs(preset_names) do
    local preset = _registry[name]
    if preset and preset.plugins then
      for _, plugin in ipairs(preset.plugins) do
        if not seen[plugin] then
          seen[plugin] = true
          table.insert(plugins, plugin)
        end
      end
    end
  end

  return plugins
end

--- Resolve all treesitter grammars across active presets.
---@param preset_names string[] List of preset names
---@return string[] grammars Unique grammar names
function M.resolve_treesitter(preset_names)
  local seen = {}
  local grammars = {}

  for _, name in ipairs(preset_names) do
    local preset = _registry[name]
    if preset and preset.treesitter then
      for _, grammar in ipairs(preset.treesitter) do
        if not seen[grammar] then
          seen[grammar] = true
          table.insert(grammars, grammar)
        end
      end
    end
  end

  return grammars
end

--- Resolve all mason tools (LSP servers + formatters + linters) across active presets.
---@param preset_names string[] List of preset names
---@return string[] tools Unique tool names
function M.resolve_mason_tools(preset_names)
  local seen = {}
  local tools = {}

  local function add(tool)
    if tool and not seen[tool] then
      seen[tool] = true
      table.insert(tools, tool)
    end
  end

  for _, name in ipairs(preset_names) do
    local preset = _registry[name]
    if preset then
      -- LSP servers
      if preset.languages then
        for _, lang_name in ipairs(preset.languages) do
          local lang = languages.get(lang_name)
          if lang and lang.lsp and lang.lsp.server then
            add(lang.lsp.server)
          end
        end
      end
      -- Formatters
      if preset.formatters then
        for _, fmt in ipairs(preset.formatters) do
          add(fmt)
        end
      end
      -- Linters
      if preset.linters then
        for _, lnt in ipairs(preset.linters) do
          add(lnt)
        end
      end
    end
  end

  return tools
end

--- Resolve all formatters by filetype across active presets.
---@param preset_names string[] List of preset names
---@return table<string, string[]> formatters_by_ft
function M.resolve_formatters(preset_names)
  local result = {}
  for _, name in ipairs(preset_names) do
    local preset = _registry[name]
    if preset and preset.languages then
      for _, lang_name in ipairs(preset.languages) do
        local lang = languages.get(lang_name)
        if lang and lang.formatter and lang.formatter.formatters_by_ft then
          for ft, formatters in pairs(lang.formatter.formatters_by_ft) do
            result[ft] = result[ft] or {}
            for _, f in ipairs(formatters) do
              local found = false
              for _, existing in ipairs(result[ft]) do
                if existing == f then
                  found = true
                  break
                end
              end
              if not found then
                table.insert(result[ft], f)
              end
            end
          end
        end
      end
    end
  end
  return result
end

--- Resolve all linters by filetype across active presets.
---@param preset_names string[] List of preset names
---@return table<string, string[]> linters_by_ft
function M.resolve_linters(preset_names)
  local result = {}
  for _, name in ipairs(preset_names) do
    local preset = _registry[name]
    if preset and preset.languages then
      for _, lang_name in ipairs(preset.languages) do
        local lang = languages.get(lang_name)
        if lang and lang.linter and lang.linter.linters_by_ft then
          for ft, linters in pairs(lang.linter.linters_by_ft) do
            result[ft] = result[ft] or {}
            for _, l in ipairs(linters) do
              local found = false
              for _, existing in ipairs(result[ft]) do
                if existing == l then
                  found = true
                  break
                end
              end
              if not found then
                table.insert(result[ft], l)
              end
            end
          end
        end
      end
    end
  end
  return result
end

--- Resolve all keymaps across active presets (last-activated-wins for duplicates).
---@param preset_names string[] List of preset names
---@return table[] keymaps Merged keymap list
function M.resolve_keymaps(preset_names)
  local result = {}
  for _, name in ipairs(preset_names) do
    local preset = _registry[name]
    if preset and preset.keymaps then
      for _, km in ipairs(preset.keymaps) do
        table.insert(result, km)
      end
    end
  end
  return result
end

--- Configure treesitter parsers from active presets.
--- Called after lazy.nvim has loaded nvim-treesitter, so we can install directly.
local function configure_treesitter(preset_names)
  local grammars = M.resolve_treesitter(preset_names)
  if #grammars == 0 then return end

  pcall(function()
    for _, parser in ipairs(grammars) do
      pcall(vim.cmd, "TSInstall " .. parser)
    end
  end)
end

--- Configure conform.nvim formatters from active presets.
local function configure_formatters(preset_names)
  local formatters = M.resolve_formatters(preset_names)
  if not next(formatters) then return end

  pcall(function()
    local conform = require("conform")
    for ft, formatters_list in pairs(formatters) do
      local existing = conform.formatters_by_ft[ft] or {}
      -- Merge: add new formatters, deduplicate
      local merged = vim.deepcopy(existing)
      for _, f in ipairs(formatters_list) do
        local found = false
        for _, e in ipairs(merged) do
          if e == f then
            found = true
            break
          end
        end
        if not found then
          table.insert(merged, f)
        end
      end
      conform.formatters_by_ft[ft] = merged
    end
  end)
end

--- Configure nvim-lint linters from active presets.
local function configure_linters(preset_names)
  local linters = M.resolve_linters(preset_names)
  if not next(linters) then return end

  pcall(function()
    local lint = require("lint")
    for ft, linters_list in pairs(linters) do
      local existing = lint.linters_by_ft[ft] or {}
      -- Merge: add new linters, deduplicate
      local merged = vim.deepcopy(existing)
      for _, l in ipairs(linters_list) do
        local found = false
        for _, e in ipairs(merged) do
          if e == l then
            found = true
            break
          end
        end
        if not found then
          table.insert(merged, l)
        end
      end
      lint.linters_by_ft[ft] = merged
    end
  end)
end

--- Configure mason ensure_installed from active presets.
--- Installs tools that aren't yet present, without re-initializing mason-lspconfig.
local function configure_mason(preset_names)
  local tools = M.resolve_mason_tools(preset_names)
  if #tools == 0 then return end

  pcall(function()
    local registry = require("mason-registry")
    for _, tool in ipairs(tools) do
      local ok, pkg = pcall(registry.get_package, tool)
      if ok and not pkg:is_installed() then
        pcall(function()
          pkg:install()
        end)
      end
    end
  end)
end

--- Apply language-specific keymaps from active presets.
--- Keymaps are buffer-local and only active when the right LSP client is attached.
local function configure_keymaps(preset_names)
  local keymaps = M.resolve_keymaps(preset_names)
  if #keymaps == 0 then return end

  local group = vim.api.nvim_create_augroup("OhMyVimPresetKeymaps", { clear = true })

  -- Collect language servers from active presets for LspAttach filtering
  local lang_servers = {}
  for _, name in ipairs(preset_names) do
    local preset = _registry[name]
    if preset and preset.languages then
      for _, lang_name in ipairs(preset.languages) do
        local lang = languages.get(lang_name)
        if lang and lang.lsp and lang.lsp.server then
          lang_servers[lang.lsp.server] = true
        end
      end
    end
  end

  -- Set keymaps on LspAttach for matching servers
  vim.api.nvim_create_autocmd("LspAttach", {
    group = group,
    callback = function(args)
      local bufnr = args.buf
      local client = vim.lsp.get_client_by_id(args.data.client_id)
      if not client then return end

      -- Check if this is a language from an active preset
      if not lang_servers[client.name] then return end

      for _, km in ipairs(keymaps) do
        local mode, lhs, rhs, opts = km[1], km[2], km[3], km[4] or {}
        local rhs_type = type(rhs)
        if rhs_type == "string" then
          vim.keymap.set(mode, lhs, rhs, vim.tbl_extend("force", opts, { buffer = bufnr }))
        elseif rhs_type == "function" then
          vim.keymap.set(mode, lhs, rhs, vim.tbl_extend("force", opts, { buffer = bufnr }))
        end
      end
    end,
  })
end

--- Activate presets (last-activated-wins for overlapping config).
--- This is the main entry point called from setup or the :OhMyVim command.
---@param preset_names string|string[] Preset name(s) to activate
function M.activate(preset_names)
  if type(preset_names) == "string" then
    preset_names = { preset_names }
  end

  for _, name in ipairs(preset_names) do
    local preset = _registry[name]
    if not preset then
      notify.warn(string.format("Preset '%s' not found", name))
    else
      -- Activate languages referenced by this preset
      if preset.languages then
        languages.activate(preset.languages)
      end

      -- Track active presets (last-activated-wins)
      -- Remove if already active (re-activate moves to end)
      for i = #_active, 1, -1 do
        if _active[i] == name then
          table.remove(_active, i)
          break
        end
      end
      table.insert(_active, name)

      -- Persist to state
      state.set_active_presets(_active)

      notify.info(string.format("Activated preset: %s", name))
    end
  end
end

--- Deactivate a preset.
---@param name string Preset name to deactivate
function M.deactivate(name)
  for i = #_active, 1, -1 do
    if _active[i] == name then
      table.remove(_active, i)
      break
    end
  end
  state.set_active_presets(_active)
end

--- Get active preset names.
---@return string[] names
function M.get_active()
  local result = {}
  for _, name in ipairs(_active) do
    table.insert(result, name)
  end
  return result
end

--- Get active preset definitions.
---@return table[] presets
function M.get_active_defs()
  local defs = {}
  for _, name in ipairs(_active) do
    if _registry[name] then
      table.insert(defs, _registry[name])
    end
  end
  return defs
end

--- Apply all plugin configurations from active presets.
--- Should be called after lazy.nvim has loaded all plugin specs.
--- This dynamically configures mason, treesitter, conform, and lint.
function M.apply_config()
  if #_active == 0 then return end

  configure_mason(_active)
  configure_treesitter(_active)
  configure_formatters(_active)
  configure_linters(_active)
  configure_keymaps(_active)
end

--- Reset active presets and languages.
function M.reset()
  _active = {}
  languages.reset_active()
  state.set_active_presets({})
end

return M

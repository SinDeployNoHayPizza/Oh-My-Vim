# oh-my-vim

A Neovim distribution for Windows — batteries-included, opinionated, fast.

## Features

- **One-command install** — PowerShell installer handles everything
- **Theme engine** — Built-in themes with live preview and caching
- **Language presets** — TypeScript, Java, C++, Dart, Kotlin with full LSP + tooling
- **Plugin management** — Powered by [lazy.nvim](https://github.com/folke/lazy.nvim)
- **TUI configurator** — Interactive settings, theme browser, plugin manager
- **Session management** — Auto-save, session picker, restore
- **First-run wizard** — Guides you through initial setup
- **Health check** — `:checkhealth ohmyvim` for diagnostics
- **Auto-updates** — Background version checking with one-click updates

## Requirements

- **Neovim** >= 0.9 ([download](https://github.com/neovim/neovim/releases))
- **Git** ([download](https://git-scm.com/download/win))
- **PowerShell** 5.1+

## Installation

### Quick Install (PowerShell)

```powershell
irm https://raw.githubusercontent.com/oh-my-vim/oh-my-vim/main/scripts/install.ps1 | iex
```

### Manual Install

```powershell
# Clone to Neovim config directory
git clone https://github.com/oh-my-vim/oh-my-vim.git $env:LOCALAPPDATA\nvim

# Open Neovim — lazy.nvim will bootstrap automatically
nvim
```

### Install Options

```powershell
.\scripts\install.ps1              # Standard install
.\scripts\install.ps1 -Force       # Reinstall (overwrite existing)
.\scripts\install.ps1 -NoBackup    # Skip backup of existing config
.\scripts\install.ps1 -SkipPlugins # Install without running plugin sync
```

## Quick Start

After installation, open Neovim:

```bash
nvim
```

1. The **first-run wizard** will guide you through choosing languages, theme, and presets
2. Run `:OhMyVim` to open the interactive configurator
3. Run `:Lazy` to manage plugins
4. Run `:checkhealth ohmyvim` to verify your setup

### Key Commands

| Command | Description |
|---------|-------------|
| `:OhMyVim` | Open the TUI configurator |
| `:OhMyVim themes` | Browse and preview themes |
| `:OhMyVim plugins` | Manage plugins |
| `:OhMyVim settings` | Edit settings interactively |
| `:OhMyVim preset list` | List available presets |
| `:OhMyVim preset activate <name>` | Activate a preset |
| `:OhMyVim version` | Show version info |
| `:OhMyVim help` | Show all commands |
| `:OhMyVimUpdate` | Check for updates |
| `:checkhealth ohmyvim` | Run health checks |

## Configuration

oh-my-vim stores its config at:

```
~/.oh-my-vim/config.lua
```

### Config Structure

```lua
local M = {}

M.version = 1
M.theme = "tokyonight"
M.presets = { "web-dev", "java" }

M.options = {
  tabstop = 2,
  shiftwidth = 2,
  number = true,
  relativenumber = true,
  -- ... see lua/ohmyvim/config/defaults.lua for all defaults
}

M.keymaps = {
  { "n", "<leader>f", ":Telescope find_files<CR>", { desc = "Find files" } },
}

M.autocmds = {}
M.lsp = {}
M.formatters = {}

return M
```

### Export/Import

```vim
" Export current config
:OhMyVim export

" Import from file
:OhMyVim import
```

## Language Support

oh-my-vim includes built-in language modules with full LSP, formatting, linting, and treesitter support.

| Language | LSP Server | Formatter | Linter | Treesitter |
|----------|-----------|-----------|--------|------------|
| TypeScript/JavaScript | typescript-language-server | prettier | eslint | typescript, javascript, tsx, jsx |
| Java | jdtls | google-java-format | checkstyle | java |
| C/C++ | clangd | clang-format | cppcheck | c, cpp |
| Dart | dartls | dart format | dartanalyzer | dart |
| Kotlin | kotlin-language-server | ktfmt | ktlint | kotlin |

## Presets

Presets bundle language support with curated plugin configurations.

| Preset | Description | Includes |
|--------|-------------|----------|
| `web-dev` | Full-stack web development | TS/JS, HTML, CSS, Tailwind, JSON |
| `java` | Enterprise Java development | Java, Maven/Gradle, Spring |
| `cpp` | C/C++ development | C, C++, CMake, debugging |
| `mobile` | Mobile development | Dart/Flutter, Kotlin |

Activate presets via the configurator or config:

```lua
M.presets = { "web-dev", "mobile" }
```

## Uninstall

```powershell
.\scripts\uninstall.ps1            # Interactive uninstall
.\scripts\uninstall.ps1 -Force     # Skip confirmation
.\scripts\uninstall.ps1 -KeepConfig # Preserve user settings
```

## Project Structure

```
oh-my-vim/
├── init.lua                     # Entry point
├── lua/ohmyvim/
│   ├── init.lua                 # Bootstrap, commands, setup
│   ├── config/
│   │   ├── init.lua             # Config load/save/validate
│   │   ├── defaults.lua         # Default options, keymaps, autocmds
│   │   └── state.lua            # Runtime state management
│   ├── plugins/
│   │   └── init.lua             # lazy.nvim wrapper
│   ├── themes/
│   │   └── init.lua             # Theme engine (compile, cache, apply)
│   ├── presets/
│   │   └── init.lua             # Preset manager
│   ├── languages/               # Language modules
│   ├── configurator/            # TUI configurator
│   ├── startup/                 # Dashboard, wizard, sessions
│   ├── update/
│   │   └── init.lua             # Auto-update checker
│   └── utils/
│       ├── notify.lua           # Notification wrapper
│       ├── path.lua             # Path utilities
│       └── health.lua           # :checkhealth integration
├── after/plugin/
│   └── ohmyvim.lua              # Post-load hooks
├── scripts/
│   ├── install.ps1              # PowerShell installer
│   └── uninstall.ps1            # PowerShell uninstaller
├── LICENSE                      # MIT License
└── README.md                    # This file
```

## Default Keymaps

| Key | Mode | Action |
|-----|------|--------|
| `<C-h/j/k/l>` | n | Navigate windows |
| `<C-Up/Down/Left/Right>` | n | Resize windows |
| `<S-l>` / `<S-h>` | n | Next/Previous buffer |
| `<leader>bd` | n | Delete buffer |
| `J` / `K` (visual) | v | Move lines up/down |
| `<` / `>` (visual) | v | Indent left/right (stay in visual) |
| `<Esc>` | n | Clear search highlight |
| `p` (visual) | v | Paste without yanking |
| `<leader>w` | n | Save file |
| `<leader>q` | n | Quit |
| `<leader>Q` | n | Force quit all |
| `<leader>e` | n | Open file explorer |

## Troubleshooting

### Plugins not installing

```vim
:Lazy sync
```

### Theme not applying

```vim
:OhMyVim themes
```

Select a theme and preview it live, then confirm to apply.

### Health check

```vim
:checkhealth ohmyvim
```

This will diagnose common issues with Neovim version, Git, lazy.nvim, themes, and presets.

### Reset to defaults

```vim
:OhMyVim reset
```

Or delete the config file:

```powershell
Remove-Item ~/.oh-my-vim/config.lua
```

### Check for updates

```vim
:OhMyVimUpdate
```

## FAQ

**Q: Can I use this on Linux/macOS?**
A: oh-my-vim is designed for Windows, but the Lua modules are cross-platform. The PowerShell scripts are Windows-only.

**Q: How do I add custom themes?**
A: Place theme files in `~/.oh-my-vim/themes/` — they'll be auto-discovered by the theme registry.

**Q: Can I use my own Neovim config alongside oh-my-vim?**
A: oh-my-vim replaces `init.lua` and `lua/`. For custom config, use `~/.oh-my-vim/config.lua` or the `:OhMyVim settings` editor.

**Q: How do I disable a preset?**
A: Use `:OhMyVim preset deactivate <name>` or remove it from `config.lua`.

## Contributing

1. Fork the repository
2. Create a feature branch (`git checkout -b feat/my-feature`)
3. Commit your changes (`git commit -am 'feat: add my feature'`)
4. Push to the branch (`git push origin feat/my-feature`)
5. Open a Pull Request

## License

[MIT](LICENSE) - see the LICENSE file for details.

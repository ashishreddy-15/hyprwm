# Neovim Configuration

A clean, modular, and fast Neovim configuration built with [lazy.nvim](https://github.com/folke/lazy.nvim) for reproducible package management and optimized startup times.

---

## 🚀 Features

- **Package Manager**: [lazy.nvim](https://github.com/folke/lazy.nvim) with lazy-loading on keys and events.
- **Theme**: custom monochrome `colors/mono.lua`, in the desktop's Horizon palette (`quickshell/Theme.qml`, `foot.ini`), so the editor and foot are one surface.
- **File Explorers**:
  - [nvim-tree.lua](https://github.com/nvim-tree/nvim-tree.lua) for full sidebar project tree navigation and directory hijacking.
  - [oil.nvim](https://github.com/stevearc/oil.nvim) for fast buffer-like floating directory edits.
- **LSP & Tooling**:
  - Native `vim.lsp.config` (Neovim 0.11+) + [mason.nvim](https://github.com/williamboman/mason.nvim).
  - [intellij-lsp.nvim](https://github.com/JetBrains/intellij-lsp.nvim) — JetBrains' official Language Server client for Java & Kotlin (AST intelligence, quick fixes, code lenses, run/debug, decompilation).
  - [lazydev.nvim](https://github.com/folke/lazydev.nvim) for Lua and Neovim API typing.
  - Configured LSP servers: `lua_ls` (Lua), `pyright` (Python), `ts_ls` (JavaScript / TypeScript), `gopls` (Go), `yamlls` (YAML / Spring Boot application.yml), `lemminx` (XML / pom.xml).
  - Diagnostic keymaps, code actions, and inlay hint toggles.
- **Run, Debug & Test (Java)**: through intellij-lsp: run or debug the class at the cursor (tests included) or a code lens, on [nvim-dap](https://github.com/mfussenegger/nvim-dap) with intellij-lsp's own debug panel.
- **Java toolchain**: Java and Maven from [SDKMAN](https://sdkman.io); `default_sdk` follows `~/.sdkman/candidates/java/current`.
- **Completion**: [nvim-cmp](https://github.com/hrsh7th/nvim-cmp) with LuaSnip, [friendly-snippets](https://github.com/rafamadriz/friendly-snippets), and LSP/buffer/path sources.
- **Syntax Highlighting**: [nvim-treesitter](https://github.com/nvim-treesitter/nvim-treesitter) (C, Lua, Vim, Bash, Python, JS, TS, Go, Java, XML, YAML, Markdown).
- **Fuzzy Finder**: [telescope.nvim](https://github.com/nvim-telescope/telescope.nvim) with C-accelerated [telescope-fzf-native.nvim](https://github.com/nvim-telescope/telescope-fzf-native.nvim).
- **Formatting**:
  - Java & Kotlin: IntelliJ's own `format_on_save` (conform skips them, so they are formatted once).
  - [conform.nvim](https://github.com/stevearc/conform.nvim) for Lua (`stylua`), Python (`black`), and XML (`xmlformatter`); Go, JS/TS and YAML fall back to their language server.
- **Git Integration**: [gitsigns.nvim](https://github.com/lewis6991/gitsigns.nvim) with hunk navigation and line blame.
- **Productivity & UI**:
  - [bufferline.nvim](https://github.com/akinsho/bufferline.nvim) for visual tabs with unsaved indicator (`●`), LSP diagnostic badges, and buffer switching.
  - [toggleterm.nvim](https://github.com/akinsho/toggleterm.nvim) for persistent terminal drawers and floating terminals without polluting buffers.
  - [which-key.nvim](https://github.com/folke/which-key.nvim) for contextual keybinding hints.
  - [mini.nvim](https://github.com/echasnovski/mini.nvim) (`mini.pairs`, `mini.surround`, `mini.statusline`, `mini.bufremove`).

---

## 📂 Project Structure

```text
~/.config/nvim/
├── init.lua                # Entry point & lazy.nvim bootstrapping
├── lazy-lock.json          # Locked plugin versions
├── colors/
│   └── mono.lua            # The colorscheme (Horizon palette)
└── lua/
    ├── config/
    │   ├── keymaps.lua     # General ergonomic keybindings
    │   └── options.lua     # Editor options and settings
    └── plugins/
        ├── bufferline.lua    # Top tabline with unsaved modified indicators (●)
        ├── colorscheme.lua   # Loads colors/mono.lua
        ├── completion.lua    # nvim-cmp, LuaSnip & friendly-snippets
        ├── conform.lua       # Formatter configuration (stylua, black, xmlformatter)
        ├── gitsigns.lua      # Git decorations & hunk actions
        ├── intellij-lsp.lua  # JetBrains IntelliJ Language Server client (Java & Kotlin)
        ├── lsp.lua           # LSP setup (yamlls, lemminx, lua_ls, pyright, ts_ls, gopls)
        ├── mini.lua          # mini.nvim modules
        ├── nvim-tree.lua     # NvimTree sidebar & directory handler
        ├── oil.lua           # Oil floating file manager
        ├── telescope.lua     # Fuzzy search with fzf-native
        ├── toggleterm.lua    # Persistent terminal drawers (Ctrl+\) and floats
        ├── treesitter.lua    # Treesitter parsing
        └── which-key.lua     # WhichKey menu
```

---

## ⌨️ Keybindings

Leader key is mapped to `<Space>`.

### General & Navigation
| Key | Mode | Description |
| --- | --- | --- |
| `jj` or `jk` | Insert | Exit to Normal mode |
| `<Esc>` or `<leader>h` | Normal | Clear search highlights (`:nohlsearch`) |
| `<leader>w` | Normal | Save file (`:w`) |
| `<leader>q` | Normal | Quit window (`:q`) |
| `<leader>Q` | Normal | Force quit all (`:qa!`) |
| `<C-h/j/k/l>` | Normal | Navigate split windows |
| `<leader>sv` / `<leader>sh` | Normal | Split vertical / horizontal |
| `<leader>se` / `<leader>sx` | Normal | Equalize splits / Close split |
| `<C-Up/Down/Left/Right>` | Normal | Resize splits |
| `<S-h>` / `<S-l>` or `[b` / `]b` | Normal | Previous / Next buffer tab (BufferLine) |
| `<leader>bp` | Normal | Pick buffer tab interactively |
| `<leader>bc` | Normal | Pick buffer tab to close |
| `<leader>bd` | Normal | Delete buffer safely (preserves splits) |
| `<C-d>` / `<C-u>` | Normal | Half-page down / up (centered) |
| `n` / `N` | Normal | Search next / previous (centered) |
| `<A-j>` / `<A-k>` | Visual / Normal | Move selected line(s) down / up |
| `<` / `>` | Visual | Indent left / right (maintains selection) |
| `<leader>p` | Visual | Paste over selection, keeping the register |
| `<leader>D` | Normal (+ motion) / Visual | Delete without yanking (`<leader>Dd` a line, `<leader>Dw` a word) |

### File Explorers
| Key | Mode | Description |
| --- | --- | --- |
| `<leader>e` | Normal | Toggle NvimTree sidebar |
| `<leader>o` | Normal | Focus NvimTree sidebar |
| `-` | Normal | Open Oil floating file explorer |

### Fuzzy Finder (Telescope)
| Key | Mode | Description |
| --- | --- | --- |
| `<leader>ff` | Normal | Find files |
| `<leader>fg` | Normal | Live grep |
| `<leader>fr` | Normal | Recent files |
| `<leader>fs` | Normal | Document symbols |
| `<leader>fd` | Normal | Workspace diagnostics |
| `<leader>fS` | Normal | Workspace symbols (any language server) |
| `<leader><space>` | Normal | Open buffers list |

### LSP & Code
| Key | Mode | Description |
| --- | --- | --- |
| `gd` | Normal | Go to definition |
| `gD` | Normal | Go to declaration |
| `gI` | Normal | Go to implementation |
| `grr` | Normal | References / usages (Telescope; IntelliJ's live preview in Java) |
| `K` | Normal | Hover documentation |
| `<leader>rn` | Normal | Rename symbol |
| `<leader>ca` | Normal | Code actions |
| `<leader>cf` | Normal / Visual | Format buffer (Conform) |
| `<leader>cd` | Normal | Show line diagnostics float |
| `<leader>ci` / `<leader>co` | Normal | Call hierarchy: incoming / outgoing calls |
| `<leader>ct` / `<leader>cT` | Normal | Type hierarchy: subtypes / supertypes |
| `[d` / `]d` | Normal | Jump to previous / next diagnostic |
| `<leader>ti` | Normal | Toggle LSP inlay hints |

### Java & Kotlin (IntelliJ LSP)
| Key | Mode | Description |
| --- | --- | --- |
| `<leader>rr` | Normal | Run main class at cursor |
| `<leader>rd` | Normal | Debug class at cursor |
| `<leader>rl` | Normal | Run code lens on current line |
| `grr` | Normal | IntelliJ references with live floating preview |
| `<leader>db` / `<leader>dB` | Normal | Toggle breakpoint / breakpoint with a condition |
| `<leader>dc` | Normal | Continue |
| `<leader>dn` / `<leader>di` / `<leader>do` | Normal | Step over / into / out |
| `<leader>dq` | Normal | Stop the debug session |
| `<leader>de` / `<leader>dw` | Normal / Visual | Evaluate / watch the expression at the cursor |
| `<leader>dv` | Normal | Open the debug panel (call stack, locals, watches) |
| `gra` | Normal | IntelliJ intentions and quick fixes |
| `:IntellijLspLicense` | Command | Manage license (30-day trial / JetBrains Account) |

### Git (Gitsigns)
| Key | Mode | Description |
| --- | --- | --- |
| `]h` / `[h` | Normal | Next / previous git hunk |
| `<leader>gp` | Normal | Preview hunk |
| `<leader>gb` | Normal | Toggle current line blame |

### Terminal (ToggleTerm)
| Key | Mode | Description |
| --- | --- | --- |
| `<C-\>` | Normal / Terminal | Toggle persistent bottom terminal drawer |
| `<leader>Tt` | Normal | Toggle horizontal drawer terminal |
| `<leader>Tf` | Normal | Toggle centered floating terminal |
| `<leader>Tv` | Normal | Toggle vertical side terminal split |
| `<Esc><Esc>` | Terminal | Exit terminal mode to normal mode |

### Build Tools (Maven & Gradle)

`mvn` is SDKMAN's; Gradle projects use their own `./gradlew`.

| Key | Mode | Description |
| --- | --- | --- |
| `<leader>mb` | Normal | Maven: Build (`clean install -DskipTests`) |
| `<leader>mr` | Normal | Maven: Run (`spring-boot:run`) |
| `<leader>mt` | Normal | Maven: Test (`mvn test`) |
| `<leader>mT` | Normal | Maven: Clean test (`mvn clean test`) |
| `<leader>mc` | Normal | Maven: Clean (`mvn clean`) |
| `<leader>mp` | Normal | Maven: Package (`mvn clean package -DskipTests`) |
| `<leader>Gb` | Normal | Gradle: Build (`gradlew build -x test`) |
| `<leader>Gr` | Normal | Gradle: Run (`gradlew bootRun`) |
| `<leader>Gt` | Normal | Gradle: Test (`gradlew test`) |
| `<leader>GT` | Normal | Gradle: Clean test (`gradlew clean test`) |
| `<leader>Gc` | Normal | Gradle: Clean (`gradlew clean`) |
| `<leader>Gp` | Normal | Gradle: Package (`gradlew bootJar`) |

---

## 🛠️ Installation

This is the `nvim` stow package of the hyprwm repo; `./install.sh` links it, or by hand:

```bash
cd ~/hyprwm && stow nvim
nvim
```
Plugins are cloned on first start by `lazy.nvim`, and Mason installs the language servers and formatters (it needs `go` for gopls and `npm` for pyright, ts_ls and yamlls). Java and Maven come from SDKMAN (see the repo README). The IntelliJ server (~386 MB) downloads in the background when Neovim first starts; `:IntellijLspLicense` starts the trial or signs in.

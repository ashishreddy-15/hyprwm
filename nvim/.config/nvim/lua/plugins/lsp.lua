return {
  {
    "folke/lazydev.nvim",
    ft = "lua",
    opts = {
      library = {
        { path = "${3rd}/luv/library", words = { "vim%.uv" } },
      },
    },
  },
  {
    "neovim/nvim-lspconfig",
    dependencies = {
      "williamboman/mason.nvim",
      "williamboman/mason-lspconfig.nvim",
      "WhoIsSethDaniel/mason-tool-installer.nvim",
      "hrsh7th/cmp-nvim-lsp",
    },
    config = function()
      require("mason").setup()

      -- Broadcast nvim-cmp completion capabilities to LSP servers
      local capabilities = vim.lsp.protocol.make_client_capabilities()
      local has_cmp, cmp_nvim_lsp = pcall(require, "cmp_nvim_lsp")
      if has_cmp then
        capabilities = cmp_nvim_lsp.default_capabilities(capabilities)
      end

      -- Configure global defaults for all LSP servers via native vim.lsp.config (Neovim 0.11+)
      vim.lsp.config("*", {
        capabilities = capabilities,
      })

      -- Server-specific configuration overrides
      vim.lsp.config("lua_ls", {
        settings = {
          Lua = {
            diagnostics = {
              globals = { "vim" },
            },
            workspace = {
              checkThirdParty = false,
            },
          },
        },
      })

      -- YAML LSP with Spring Boot application.yml schema
      vim.lsp.config("yamlls", {
        settings = {
          yaml = {
            keyOrdering = false,
            format = { enable = true },
            validate = true,
            schemas = {
              -- Spring Boot application.yml IntelliSense
              ["https://json.schemastore.org/spring-boot-application.json"] = {
                "application*.yml",
                "application*.yaml",
              },
              -- Maven POM (handled via XML LSP, but YAML schema for reference)
            },
          },
        },
      })

      -- Automatically install LSP servers and enable them via vim.lsp.enable()
      -- Mason needs go (gopls) and npm (pyright, ts_ls, yamlls) to install these.
      -- Note: Java & Kotlin LSP is managed separately by JetBrains/intellij-lsp.nvim
      require("mason-lspconfig").setup({
        ensure_installed = {
          "lua_ls",   -- Lua (this Neovim configuration)
          "pyright",  -- Python
          "ts_ls",    -- JavaScript & TypeScript
          "gopls",    -- Go
          "yamlls",   -- YAML (application.yml / Docker Compose / CI configs)
          "lemminx",  -- XML (Maven pom.xml)
        },
        automatic_enable = true,
      })

      -- Automatically install formatters used by conform.nvim
      require("mason-tool-installer").setup({
        ensure_installed = {
          "stylua",
          "black",
          "xmlformatter", -- XML formatter
        },
      })

      -- Diagnostic keymaps (accessible globally, using Neovim 0.11+ vim.diagnostic.jump)
      vim.keymap.set("n", "<leader>cd", vim.diagnostic.open_float, { desc = "Line Diagnostics" })
      vim.keymap.set("n", "[d", function()
        vim.diagnostic.jump({ count = -1, float = true })
      end, { desc = "Previous Diagnostic" })
      vim.keymap.set("n", "]d", function()
        vim.diagnostic.jump({ count = 1, float = true })
      end, { desc = "Next Diagnostic" })

      -- LSP keymaps on attach. Pickers are telescope's, loaded when first used.
      local function picker(name)
        return function()
          require("telescope.builtin")[name]()
        end
      end

      vim.api.nvim_create_autocmd("LspAttach", {
        callback = function(event)
          local client = vim.lsp.get_client_by_id(event.data.client_id)
          if not client then
            return
          end
          local buf = event.buf
          local is_intellij = client.name == "intellij" -- JetBrains/intellij-lsp.nvim (Java, Kotlin)
          local map = function(keys, func, desc)
            vim.keymap.set("n", keys, func, { buffer = buf, desc = "LSP: " .. desc })
          end
          local supports = function(method)
            return client:supports_method(method, buf)
          end

          -- Navigation & References
          map("gd", picker("lsp_definitions"), "Goto Definition")
          map("gD", vim.lsp.buf.declaration, "Goto Declaration")
          map("gI", picker("lsp_implementations"), "Goto Implementation")
          -- grr is Neovim's own references key (with grn, gra, gri); a `gr` map would make them all
          -- wait. In Java buffers intellij-lsp maps grr to its live-preview list instead.
          if not is_intellij then
            map("grr", picker("lsp_references"), "Goto References / Usages")
          end

          -- Hierarchies and symbols, for every server that has them
          if supports("textDocument/prepareCallHierarchy") then
            map("<leader>ci", picker("lsp_incoming_calls"), "Incoming Calls")
            map("<leader>co", picker("lsp_outgoing_calls"), "Outgoing Calls")
          end
          if supports("textDocument/prepareTypeHierarchy") then
            map("<leader>ct", function() vim.lsp.buf.typehierarchy("subtypes") end, "Subtypes")
            map("<leader>cT", function() vim.lsp.buf.typehierarchy("supertypes") end, "Supertypes")
          end
          if supports("workspace/symbol") then
            map("<leader>fS", picker("lsp_dynamic_workspace_symbols"), "Workspace Symbols")
          end

          -- Actions & Documentation
          map("K", vim.lsp.buf.hover, "Hover Documentation")
          map("<leader>rn", vim.lsp.buf.rename, "Rename Symbol")
          map("<leader>ca", vim.lsp.buf.code_action, "Code Action")

          -- Toggle Inlay Hints
          if supports("textDocument/inlayHint") then
            map("<leader>ti", function()
              local is_enabled = vim.lsp.inlay_hint.is_enabled({ bufnr = buf })
              vim.lsp.inlay_hint.enable(not is_enabled, { bufnr = buf })
            end, "Toggle Inlay Hints")
          end

          -- intellij-lsp puts its breakpoint keys on <leader>b / <leader>B, which collide with the
          -- buffer keys (<leader>bd, bp, bc). Move them beside its other debug keys (<leader>dc, dn,
          -- di, do, dq, de, dw, dv). Its own on_attach runs right after LspAttach, hence the schedule.
          if is_intellij then
            vim.schedule(function()
              if not vim.api.nvim_buf_is_valid(buf) then
                return
              end
              pcall(vim.keymap.del, "n", "<leader>b", { buffer = buf })
              pcall(vim.keymap.del, "n", "<leader>B", { buffer = buf })
              local dmap = function(keys, func, desc)
                vim.keymap.set("n", keys, func, { buffer = buf, desc = "IntelliJ: " .. desc })
              end
              dmap("<leader>db", function() require("dap").toggle_breakpoint() end, "toggle a breakpoint")
              dmap("<leader>dB", function()
                local condition = vim.fn.input("Breakpoint condition: ")
                if condition ~= "" then
                  require("dap").set_breakpoint(condition)
                end
              end, "breakpoint with a condition")
            end)
          end
        end,
      })
    end,
  },
}

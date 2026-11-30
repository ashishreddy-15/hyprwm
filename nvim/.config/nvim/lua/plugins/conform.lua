return {
  "stevearc/conform.nvim",
  event = { "BufWritePre" },
  cmd = { "ConformInfo" },
  keys = {
    {
      "<leader>cf",
      function()
        require("conform").format({ async = true, lsp_format = "fallback" })
      end,
      mode = { "n", "v" },
      desc = "Format buffer",
    },
  },
  opts = {
    formatters_by_ft = {
      lua = { "stylua" },
      python = { "black" },
      xml = { "xmlformatter" },
    },
    -- Everything else falls back to its language server (gopls, ts_ls, yamlls). Java and Kotlin
    -- are skipped: intellij-lsp formats them on save itself, and doing it here too formatted twice.
    format_on_save = function(bufnr)
      local ft = vim.bo[bufnr].filetype
      if ft == "java" or ft == "kotlin" then
        return
      end
      return { timeout_ms = 500, lsp_format = "fallback" }
    end,
  },
}

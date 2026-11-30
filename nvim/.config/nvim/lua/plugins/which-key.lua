return {
  "folke/which-key.nvim",
  event = "VeryLazy",
  opts = {
    spec = {
      { "<leader>b", group = "Buffer" },
      { "<leader>c", group = "Code / LSP" },
      { "<leader>d", group = "Debug (Java)" },
      { "<leader>f", group = "Find / Telescope" },
      { "<leader>g", group = "Git" },
      { "<leader>G", group = "Gradle" },
      { "<leader>m", group = "Maven" },
      { "<leader>r", group = "Run / Rename" },
      { "<leader>s", group = "Split Window" },
      { "<leader>t", group = "Toggle" },
      { "<leader>T", group = "Terminal" },
      { "<leader>x", group = "Diagnostics / Quickfix" },
    },
  },
}

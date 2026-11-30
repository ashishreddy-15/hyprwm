-- Java & Kotlin: JetBrains' IntelliJ language server (needs an IntelliJ IDEA Ultimate licence after
-- a 30-day trial: :IntellijLspLicense). Running, debugging and tests go through it too
-- (<leader>rr, <leader>rd, the code lenses), on nvim-dap.
return {
  "JetBrains/intellij-lsp.nvim",
  dependencies = { "mfussenegger/nvim-dap" },
  opts = {
    -- Auto-download and cache the published intellij-server bundle for your platform
    server_download = true,

    -- The JDK used to analyze projects that don't name one: SDKMAN's default Java
    -- (`sdk default java <version>` changes it)
    default_sdk = vim.fn.expand("$HOME/.sdkman/candidates/java/current"),

    -- Keep our own colorscheme (colors/mono.lua)
    colorscheme = false,

    -- Format on every save using IntelliJ's code style engine (conform leaves Java to this)
    format_on_save = true,

    -- Integrated DAP run/debug via IntelliJ
    run = true,
    debug = true,
    build_before_run = true,

    -- Its hierarchy and symbol keys (<leader>ts/tu/ci/co/ws) are off: lsp.lua maps the same
    -- features for every language, and <leader>ws would make <leader>w (save) wait.
    keymaps = false,

    -- Editor features
    inlay_hints = true,
    decompiler = true, -- decompiles JDK and library classes automatically
    file_templates = true, -- template skeletons for new Java/Kotlin classes
    references = true, -- grr opens live-previewing references list
    folding = true,
  },
}

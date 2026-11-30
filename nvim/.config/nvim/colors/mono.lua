-- Minimal monochrome + one accent
vim.cmd("highlight clear")
if vim.fn.exists("syntax_on") == 1 then vim.cmd("syntax reset") end
vim.o.termguicolors = true
vim.g.colors_name = "mono"

-- Two palettes, picked by 'background' (Neovim sets it from the terminal at start and again whenever the terminal
-- reports a light/dark change, and setting it re-sources this scheme). The dark one is the desktop's Horizon palette
-- (quickshell/Theme.qml, foot.ini), so the editor and the terminal it runs in are one surface. foot only has a dark
-- palette; the light one is kept for terminals that report a light background.
-- `muted` sits between text and dim (operators, punctuation); `comment` is dim lifted to a readable contrast;
-- `sel` is the selection/current-item background.
local light = vim.o.background == "light"
local c, syn
if light then
  c = {
    bg = "#ececea", surface = "#f3f3f1", raised = "#fafaf9", border = "#d3d3d0", sel = "#d3d3d0",
    dim = "#6b7177", muted = "#555b61", fg = "#3a3f44", bright = "#15181b",
    accent = "#4d6379", red = "#95434a", amber = "#80631a",
  }
  c.comment = c.dim
  -- The same hue families as the dark set, but more saturated: on a light background, dark muted colours all read
  -- as "dark grey". Each has a contrast of at least 4.5 on the background (contrast in brackets).
  syn = {
    keyword = "#2f5f9e",   -- blue          (5.5)   public, class, if, return
    type    = "#23784a",   -- green         (4.6)   String, List, int, MyClass
    fn      = c.bright,    -- near-black    (15)    methods and functions
    field   = "#0f6e80",   -- teal          (5.0)   this.name, record components
    string  = "#8a5800",   -- ochre         (5.1)   "text", 'c'
    const   = "#b02e45",   -- red           (5.3)   42, true, null, MAX_SIZE, enum constants
    annot   = "#7a3fb0",   -- purple        (5.6)   @Override, @Service
  }
else
  -- Horizon (Theme.qml). fg is foot's regular7, a step below Theme's fg (bright here), so plain code is not glaring.
  c = {
    bg = "#0f110d", surface = "#161a14", raised = "#222820", border = "#2e342a", sel = "#222820",
    dim = "#5a6152", comment = "#7a8270", muted = "#8c9384", fg = "#cccfc6", bright = "#e6e8e1",
    accent = "#6fa3b8", red = "#e05555", amber = "#db892d",
  }
  -- Code gets a few hues so its parts are easy to tell apart (the interface above stays monochrome): foot's own
  -- palette (regular2/4/5/6), so code in the editor matches the terminal. Constants are amber softened to sand, so a
  -- number never reads as a warning. Contrast on the background in brackets (comments 4.75).
  syn = {
    keyword = "#6fa3b8",   -- accent blue   (6.9)   public, class, if, return
    type    = "#7fbfb5",   -- teal          (9.1)   String, List, int, MyClass
    fn      = c.bright,    -- bright        (15)    methods and functions
    field   = "#a9c4d0",   -- mist, lifted  (10)    this.name, record components
    string  = "#8fb98b",   -- green         (8.6)   "text", 'c'
    const   = "#d9a86c",   -- sand          (8.8)   42, true, null, MAX_SIZE, enum constants
    annot   = "#b294bb",   -- purple        (7.1)   @Override, @Service
  }
end
local function hl(g, o) vim.api.nvim_set_hl(0, g, o) end

local groups = {
  Normal = { fg = c.fg, bg = c.bg }, NormalNC = { fg = c.fg, bg = c.bg },
  NormalFloat = { fg = c.fg, bg = c.surface }, FloatBorder = { fg = c.border, bg = c.surface },
  FloatTitle = { fg = c.accent, bg = c.surface },
  Cursor = { fg = c.bg, bg = c.fg }, CursorLine = { bg = c.surface }, CursorLineNr = { fg = c.accent },
  LineNr = { fg = c.dim }, SignColumn = { bg = c.bg }, ColorColumn = { bg = c.surface },
  Visual = { bg = c.sel }, Search = { fg = c.bg, bg = c.accent }, IncSearch = { fg = c.bg, bg = c.amber },
  CurSearch = { fg = c.bg, bg = c.amber }, MatchParen = { fg = c.accent, bold = true },
  VertSplit = { fg = c.border }, WinSeparator = { fg = c.border },
  StatusLine = { fg = c.fg, bg = c.surface }, StatusLineNC = { fg = c.muted, bg = c.surface },
  Pmenu = { fg = c.fg, bg = c.surface }, PmenuSel = { fg = c.accent, bg = c.sel },
  PmenuSbar = { bg = c.surface }, PmenuThumb = { bg = c.dim },
  TabLine = { fg = c.muted, bg = c.surface }, TabLineSel = { fg = c.accent, bg = c.bg }, TabLineFill = { bg = c.surface },
  Folded = { fg = c.muted, bg = c.surface }, NonText = { fg = c.dim }, Whitespace = { fg = c.border },
  EndOfBuffer = { fg = c.bg }, Directory = { fg = c.accent }, Title = { fg = c.fg, bold = true },
  ErrorMsg = { fg = c.red }, WarningMsg = { fg = c.amber }, MoreMsg = { fg = c.accent }, Question = { fg = c.accent },
  -- syntax (see `syn` above)
  Comment = { fg = c.comment, italic = true }, Constant = { fg = syn.const }, String = { fg = syn.string },
  Character = { fg = syn.string }, Number = { fg = syn.const }, Boolean = { fg = syn.const }, Float = { fg = syn.const },
  Identifier = { fg = c.fg }, Function = { fg = syn.fn },
  Statement = { fg = syn.keyword }, Keyword = { fg = syn.keyword }, Conditional = { fg = syn.keyword },
  Repeat = { fg = syn.keyword }, Exception = { fg = syn.keyword }, Label = { fg = syn.keyword },
  Operator = { fg = c.muted }, PreProc = { fg = syn.keyword }, Include = { fg = syn.keyword },
  Type = { fg = syn.type }, StorageClass = { fg = syn.keyword }, Structure = { fg = syn.type },
  Special = { fg = syn.annot }, SpecialChar = { fg = syn.annot }, Delimiter = { fg = c.muted },
  Underlined = { fg = c.accent, underline = true }, Todo = { fg = c.amber, bold = true },
  Error = { fg = c.red },
  -- diagnostics
  DiagnosticError = { fg = c.red }, DiagnosticWarn = { fg = c.amber },
  DiagnosticInfo = { fg = c.muted }, DiagnosticHint = { fg = c.dim },
  DiagnosticUnderlineError = { undercurl = true, sp = c.red }, DiagnosticUnderlineWarn = { undercurl = true, sp = c.amber },
  -- diff / gitsigns
  DiffAdd = { fg = c.fg, bg = c.sel }, DiffChange = { bg = c.surface }, DiffDelete = { fg = c.red },
  DiffText = { fg = c.accent, bg = c.sel }, Added = { fg = c.muted }, Changed = { fg = c.amber }, Removed = { fg = c.red },
  GitSignsAdd = { fg = c.muted }, GitSignsChange = { fg = c.amber }, GitSignsDelete = { fg = c.red },
  -- telescope
  TelescopeBorder = { fg = c.border }, TelescopeSelection = { fg = c.accent, bg = c.sel },
  TelescopeMatching = { fg = c.accent, bold = true }, TelescopePromptPrefix = { fg = c.accent },
}
for g, o in pairs(groups) do hl(g, o) end

-- Treesitter captures (and, through Neovim's defaults, LSP semantic tokens) onto the colours above.
local ts = {
  ["@variable"] = { fg = c.fg }, ["@variable.builtin"] = { fg = syn.keyword },          -- this, super
  ["@variable.parameter"] = { fg = c.fg, italic = true },
  ["@variable.parameter.bash"] = { fg = c.fg },        -- bash calls a command's arguments "parameters": not italic
  ["@variable.member"] = { fg = syn.field }, ["@property"] = { fg = syn.field }, ["@field"] = { fg = syn.field },
  ["@function"] = { fg = syn.fn, bold = true }, ["@function.method"] = { fg = syn.fn, bold = true },
  ["@function.call"] = { fg = syn.fn }, ["@function.method.call"] = { fg = syn.fn },
  ["@function.builtin"] = { fg = syn.fn }, ["@constructor"] = { fg = syn.type },
  ["@keyword"] = { fg = syn.keyword }, ["@keyword.function"] = { fg = syn.keyword },
  ["@keyword.return"] = { fg = syn.keyword }, ["@keyword.conditional"] = { fg = syn.keyword },
  ["@keyword.repeat"] = { fg = syn.keyword }, ["@keyword.exception"] = { fg = syn.keyword },
  ["@keyword.import"] = { fg = syn.keyword }, ["@keyword.modifier"] = { fg = syn.keyword },
  ["@keyword.type"] = { fg = syn.keyword }, ["@keyword.operator"] = { fg = syn.keyword },
  ["@type"] = { fg = syn.type }, ["@type.builtin"] = { fg = syn.type }, ["@type.definition"] = { fg = syn.type },
  ["@module"] = { fg = c.muted },                                                          -- package names
  ["@attribute"] = { fg = syn.annot }, ["@annotation"] = { fg = syn.annot },
  ["@string"] = { fg = syn.string }, ["@string.escape"] = { fg = syn.annot }, ["@character"] = { fg = syn.string },
  ["@number"] = { fg = syn.const }, ["@number.float"] = { fg = syn.const }, ["@boolean"] = { fg = syn.const },
  ["@constant"] = { fg = syn.const }, ["@constant.builtin"] = { fg = syn.const },          -- null
  ["@comment"] = { fg = c.comment, italic = true }, ["@comment.documentation"] = { fg = c.comment, italic = true },
  ["@operator"] = { fg = c.muted }, ["@punctuation"] = { fg = c.muted },
  ["@punctuation.bracket"] = { fg = c.muted }, ["@punctuation.delimiter"] = { fg = c.muted },
  ["@tag"] = { fg = syn.keyword }, ["@tag.attribute"] = { fg = syn.field }, ["@tag.delimiter"] = { fg = c.muted },
  -- LSP semantic tokens that do not already map onto the captures above
  ["@lsp.type.annotation"] = { fg = syn.annot }, ["@lsp.type.modifier"] = { fg = syn.keyword },
  ["@lsp.type.enumMember"] = { fg = syn.const }, ["@lsp.type.typeParameter"] = { fg = syn.type, italic = true },
  ["@lsp.mod.static"] = { italic = true },                                                  -- static members
}
for g, o in pairs(ts) do vim.api.nvim_set_hl(0, g, o) end

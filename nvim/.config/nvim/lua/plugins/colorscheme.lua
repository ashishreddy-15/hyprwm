-- Colors live in colors/mono.lua (the desktop's Horizon palette: quickshell/Theme.qml, foot.ini)
return {
  {
    name = "mono",
    dir = vim.fn.stdpath("config"),
    lazy = false,
    priority = 1000,
    config = function()
      vim.cmd.colorscheme("mono")
    end,
  },
}

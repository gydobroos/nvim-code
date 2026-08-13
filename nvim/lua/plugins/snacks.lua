return {
  "folke/snacks.nvim",
  opts = {
    picker = {
      sources = {
        explorer = {
          hidden = true, -- show dotfiles (.env, .config, ...)
          ignored = true, -- show gitignored files
        },
      },
    },
  },
}

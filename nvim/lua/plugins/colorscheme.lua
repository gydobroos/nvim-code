-- Colourscheme.
--
-- The goal here is for nvim to blend into the terminal rather than paint its
-- own window on top of it. With `transparent`, nvim draws no background of its
-- own, so whatever your terminal is set to — colour, image, opacity — shows
-- through. Practically, it means there's no visible seam between the editor
-- pane and the claude pane sitting next to it.
--
-- Syntax highlighting is unaffected; only backgrounds are dropped.
--
-- To try other themes live: Space u C  (preview as you scroll, Enter to keep).
-- That's temporary — to make a choice stick, change `colorscheme` below.
return {
  {
    "folke/tokyonight.nvim",
    opts = {
      transparent = true,
      styles = {
        -- Side panels (the file explorer) and floating windows have their own
        -- background settings, so they need clearing separately or they'd sit
        -- as opaque blocks on an otherwise transparent screen.
        sidebars = "transparent",
        floats = "transparent",
      },
    },
  },

  -- LazyVim picks the colourscheme; state it explicitly so that a future
  -- change to LazyVim's default doesn't silently restyle your editor.
  {
    "LazyVim/LazyVim",
    opts = { colorscheme = "tokyonight" },
  },
}

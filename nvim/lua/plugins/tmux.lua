-- Seamless movement between neovim splits and tmux panes.
--
-- The tmux half of this lives in tmux/tmux.conf. Together they make C-h/j/k/l
-- walk across every pane on screen, whether the boundary is a neovim split or
-- a tmux pane border.
return {
  {
    "christoomey/vim-tmux-navigator",
    -- Load on the commands rather than at startup.
    cmd = {
      "TmuxNavigateLeft",
      "TmuxNavigateDown",
      "TmuxNavigateUp",
      "TmuxNavigateRight",
      "TmuxNavigatePrevious",
    },
    keys = {
      { "<C-h>", "<cmd>TmuxNavigateLeft<cr>", desc = "Go to left window/pane" },
      { "<C-j>", "<cmd>TmuxNavigateDown<cr>", desc = "Go to lower window/pane" },
      { "<C-k>", "<cmd>TmuxNavigateUp<cr>", desc = "Go to upper window/pane" },
      { "<C-l>", "<cmd>TmuxNavigateRight<cr>", desc = "Go to right window/pane" },
    },
  },
}

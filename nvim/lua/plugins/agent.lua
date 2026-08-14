-- Name the <leader>a group so which-key describes it instead of showing a bare
-- key. The keymaps themselves live in lua/config/agent.lua.
return {
  {
    "folke/which-key.nvim",
    opts = {
      spec = {
        { "<leader>a", group = "agent", mode = { "n", "x" } },
      },
    },
  },
}

-- Keymaps are automatically loaded on the VeryLazy event
-- Default keymaps that are always set: https://github.com/LazyVim/LazyVim/blob/main/lua/lazyvim/config/keymaps.lua
-- Add any additional keymaps here

-- <leader>a — hand the agent beside you a reference to what you are looking at.
-- See lua/config/agent.lua.
require("config.agent").setup()

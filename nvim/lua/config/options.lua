-- Options are automatically loaded before lazy.nvim startup
-- Default options that are always set: https://github.com/LazyVim/LazyVim/blob/main/lua/lazyvim/config/options.lua
-- Add any additional options here

-- ---------------------------------------------------------------------------
-- Clipboard
-- ---------------------------------------------------------------------------
-- LazyVim sets `clipboard = "unnamedplus"`, which means yanking in neovim
-- should land in the *system* clipboard. How that actually works differs per
-- machine, and getting it wrong is the most common "my setup feels different
-- on this server" papercut. So we pick a provider explicitly.
--
--   1. A real Linux desktop (X11/Wayland) -> let neovim autodetect
--      (it finds xclip / xsel / wl-copy on its own).
--   2. WSL -> bridge to the Windows clipboard via clip.exe + powershell.
--   3. Anything else, i.e. a headless server over SSH -> OSC 52, an escape
--      sequence that asks *your local terminal* to set its clipboard. This is
--      why yanking on a remote box can still paste into a local app.
local function configure_clipboard()
  -- Case 1: a native clipboard tool is present, nothing to do.
  if vim.fn.executable("wl-copy") == 1 or vim.fn.executable("xclip") == 1 or vim.fn.executable("xsel") == 1 then
    return
  end

  -- Case 2: WSL.
  local is_wsl = vim.fn.has("wsl") == 1 or (vim.uv or vim.loop).os_uname().release:lower():find("microsoft") ~= nil
  if is_wsl and vim.fn.executable("clip.exe") == 1 then
    vim.g.clipboard = {
      name = "wsl-clipboard",
      copy = {
        ["+"] = "clip.exe",
        ["*"] = "clip.exe",
      },
      paste = {
        -- Get-Clipboard returns CRLF line endings; strip the CR.
        ["+"] = 'powershell.exe -NoLogo -NoProfile -c [Console]::Out.Write($(Get-Clipboard -Raw).tostring().replace("`r", ""))',
        ["*"] = 'powershell.exe -NoLogo -NoProfile -c [Console]::Out.Write($(Get-Clipboard -Raw).tostring().replace("`r", ""))',
      },
      -- Cache what we copied so pasting our own yank doesn't pay the cost of
      -- spawning powershell (which takes a few hundred ms).
      cache_enabled = 1,
    }
    return
  end

  -- Case 3: headless / remote. OSC 52.
  -- Note this is copy-only by design: terminals refuse to let a remote program
  -- *read* your clipboard, for obvious reasons. Paste with your terminal's own
  -- paste shortcut instead.
  vim.g.clipboard = {
    name = "osc52",
    copy = {
      ["+"] = require("vim.ui.clipboard.osc52").copy("+"),
      ["*"] = require("vim.ui.clipboard.osc52").copy("*"),
    },
    paste = {
      ["+"] = function()
        return { vim.fn.split(vim.fn.getreg(""), "\n"), vim.fn.getregtype("") }
      end,
      ["*"] = function()
        return { vim.fn.split(vim.fn.getreg(""), "\n"), vim.fn.getregtype("") }
      end,
    },
  }
end

configure_clipboard()

-- ---------------------------------------------------------------------------
-- Small quality-of-life tweaks
-- ---------------------------------------------------------------------------
local opt = vim.opt

opt.relativenumber = true -- easier 5j / 12k jumps (LazyVim default, set explicitly)
opt.scrolloff = 8 -- keep 8 lines of context above/below the cursor
opt.confirm = true -- prompt to save instead of refusing to quit
opt.splitkeep = "screen" -- don't let opening a split jump the text around

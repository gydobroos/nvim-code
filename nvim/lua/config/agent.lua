-- Sending context from the editor to whichever agent is on screen.
--
-- Everything here funnels into `agent send` (bin/agent), which pastes the text
-- into the live agent's prompt *without* submitting it. That is the whole
-- design: the reference lands in the input box, you type your actual question
-- after it, and you press Enter yourself. Nothing is sent behind your back.
--
-- Because it is a paste rather than an API call, it works with any agent you
-- put in that pane — claude, codex, or the next one.

local M = {}

local function notify(msg, level)
  vim.notify(msg, level or vim.log.levels.INFO, { title = "agent" })
end

-- Run `agent <args...>`, optionally piping text to it.
local function run(args, stdin)
  if vim.fn.exepath("agent") == "" then
    notify("`agent` is not on PATH — re-run the dotfiles install.sh", vim.log.levels.ERROR)
    return
  end
  vim.system(vim.list_extend({ "agent" }, args), { stdin = stdin }, function(res)
    if res.code ~= 0 then
      notify(vim.trim(res.stderr ~= "" and res.stderr or "failed"), vim.log.levels.ERROR)
    end
  end)
end

local function send(text)
  run({ "send" }, text)
end

-- Path as the agent will see it: relative to the directory it was started in,
-- which `dev` makes the same directory nvim was started in.
local function relpath(buf)
  local name = vim.api.nvim_buf_get_name(buf or 0)
  if name == "" then
    return nil
  end
  return vim.fn.fnamemodify(name, ":.")
end

-- While a visual selection is active the '< and '> marks still hold the
-- *previous* selection, so read the live positions instead.
local function visual_lines()
  local a = vim.fn.getpos("v")[2]
  local b = vim.fn.getpos(".")[2]
  if a > b then
    a, b = b, a
  end
  return a, b
end

local function leave_visual()
  local esc = vim.api.nvim_replace_termcodes("<Esc>", true, false, true)
  vim.api.nvim_feedkeys(esc, "n", false)
end

-- A trailing space every time, so the cursor is ready for your question.
local function mention(path, range)
  return "@" .. path .. (range and (" " .. range) or "") .. " "
end

--- Reference the current file.
function M.file()
  local path = relpath()
  if not path then
    return notify("this buffer has no file", vim.log.levels.WARN)
  end
  send(mention(path))
end

--- Reference the current file and the cursor line.
function M.line()
  local path = relpath()
  if not path then
    return notify("this buffer has no file", vim.log.levels.WARN)
  end
  send(mention(path, "L" .. vim.fn.line(".")))
end

--- Reference the current file and the selected line range.
function M.range()
  local path = relpath()
  local first, last = visual_lines()
  leave_visual()
  if not path then
    return notify("this buffer has no file", vim.log.levels.WARN)
  end
  send(mention(path, "L" .. first .. "-" .. last))
end

--- Send the selected lines themselves, fenced and labelled.
--- Use this when the code matters more than where it lives — a snippet from a
--- scratch buffer, or something you are about to change beyond recognition.
function M.quote()
  local first, last = visual_lines()
  leave_visual()
  local path = relpath() or "(unsaved buffer)"
  local body = table.concat(vim.fn.getline(first, last), "\n")
  send(table.concat({
    path .. " L" .. first .. "-" .. last,
    "```" .. (vim.bo.filetype or ""),
    body,
    "```",
    "",
  }, "\n"))
end

--- Reference every file you have open.
--- Listed but not-yet-loaded buffers count: they are still files you opened,
--- and they still show up in :ls and the buffer switcher.
function M.buffers()
  local seen, paths = {}, {}
  for _, buf in ipairs(vim.api.nvim_list_bufs()) do
    if vim.bo[buf].buflisted and vim.bo[buf].buftype == "" then
      local path = relpath(buf)
      if path and not seen[path] then
        seen[path] = true
        paths[#paths + 1] = mention(path)
      end
    end
  end
  if #paths == 0 then
    return notify("no files open", vim.log.levels.WARN)
  end
  send(table.concat(paths))
end

--- Reference every file changed since HEAD, untracked ones included — a file
--- you just created is usually the most relevant thing in the change.
--- --relative keeps the paths anchored to nvim's cwd rather than the repo
--- root, for the case where you opened the editor inside a subdirectory.
function M.changed()
  local git = function(args)
    local out = vim.system(vim.list_extend({ "git" }, args)):wait()
    if out.code ~= 0 then
      return nil
    end
    return vim.split(vim.trim(out.stdout), "\n", { trimempty = true })
  end

  local tracked = git({ "diff", "--name-only", "--relative", "HEAD" })
  if not tracked then
    return notify("not a git repository", vim.log.levels.WARN)
  end
  local untracked = git({ "ls-files", "--others", "--exclude-standard" }) or {}

  local seen, paths = {}, {}
  for _, path in ipairs(vim.list_extend(tracked, untracked)) do
    if not seen[path] then
      seen[path] = true
      paths[#paths + 1] = mention(path)
    end
  end
  if #paths == 0 then
    return notify("no changes since HEAD", vim.log.levels.WARN)
  end
  send(table.concat(paths))
end

function M.focus()
  run({ "focus" })
end
function M.swap()
  run({ "swap" })
end
function M.handoff()
  run({ "handoff" })
end

function M.setup()
  local map = function(mode, lhs, rhs, desc)
    vim.keymap.set(mode, lhs, rhs, { desc = desc, silent = true })
  end

  map("n", "<leader>af", M.file, "Send file reference")
  map("n", "<leader>al", M.line, "Send file + cursor line")
  map("x", "<leader>al", M.range, "Send file + selected lines")
  map("x", "<leader>ay", M.quote, "Send selected code")
  map("n", "<leader>ab", M.buffers, "Send all open buffers")
  map("n", "<leader>ad", M.changed, "Send files changed since HEAD")

  map("n", "<leader>aa", M.focus, "Go to the agent")
  map("n", "<leader>as", M.swap, "Swap claude <-> codex")
  map("n", "<leader>ah", M.handoff, "Hand off to the other agent")
end

return M

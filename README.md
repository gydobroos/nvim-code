# nvim-code

A keyboard-driven agentic workspace: Neovim + tmux + a coding agent, set up
identically on every machine by one script.

```
┌───────────────────────────┬────────────────────┐
│  nvim                     │  claude ⇄ codex    │
│  ├─ explorer (Space e)    │  one slot,         │
│  └─ editor                │  both running      │
└───────────────────────────┴────────────────────┘
   tmux window "code" — Ctrl+h / Ctrl+l crosses the border
                        Alt+a trades the agents
```

---

## Install

One line on a fresh server:

```bash
curl -fsSL https://raw.githubusercontent.com/gydobroos/nvim-code/main/install.sh \
  | DOTFILES_REPO=https://github.com/gydobroos/nvim-code bash
```

Or clone first, if you'd rather read the script before running it:

```bash
git clone https://github.com/gydobroos/nvim-code ~/.dotfiles
~/.dotfiles/install.sh
```

(That clones over HTTPS, so it works on a server with no SSH key of yours on
it. If the box does have your key, use `git@github.com:gydobroos/nvim-code.git`
instead.)

The script is idempotent. Existing configs are moved to `*.bak.<timestamp>`
rather than overwritten.

**One step it can't do for you:** install a [Nerd Font](https://www.nerdfonts.com/font-downloads)
on whichever machine runs your *terminal* — your laptop, not the server — and
select it in the terminal's settings. Without it every icon is a hollow box.
On WSL that means installing the font in Windows and picking it in Windows
Terminal.

---

## Daily use

```bash
dev                 # workspace for the current directory
dev ~/code/api      # workspace for that project
```

`dev` names the tmux session after the directory, so running it again
re-attaches to the session you already had — including whatever Claude was
in the middle of. You can close your laptop, drop the SSH connection, come
back tomorrow and `dev` puts you back exactly where you were, with the agent
still running.

---

## Navigating the workspace

There are three nested things on your screen. Once you see the nesting, the
keys stop feeling arbitrary:

```
tmux session  "myproject"            one per project, survives disconnect
│
├── window "code"                    ← Alt+1
│   │
│   ├── pane: nvim  ─────────────┐
│   │   ├── split: explorer      │   ← Ctrl+h/j/k/l moves anywhere
│   │   └── split: editor        │      inside this whole box,
│   │                            │      including across the pane
│   └── pane: claude  ───────────┘      border into the agent
│
├── window "shell"                   ← Alt+2
│
└── window "codex"                   ← the benched agent, Alt+a to
                                       bring it on screen
```

**Two keys do almost everything:**

| Keys | Moves between | No prefix needed |
| --- | --- | --- |
| `Ctrl` + `h` `j` `k` `l` | Anything side by side *on screen* — nvim splits and tmux panes alike | yes |
| `Alt` + `1` / `2` | Whole windows: `code` ↔ `shell` | yes |

The important part: **`Ctrl+h/l` does not care whether the thing next to you is
an nvim split or the claude pane.** From the editor, `Ctrl+l` lands in claude.
From claude, `Ctrl+h` goes back to the editor. From the editor, `Ctrl+h` goes
to the file explorer. It's one continuous left-to-right space, and you never
have to think about which program owns the next box over.

`Alt+1` / `Alt+2` are different in kind — they swap the *entire screen* between
your `code` window and your `shell` window. Use `shell` for running tests, git,
anything you don't want stealing space from the editor.

### The three common moves

| You want to… | Press |
| --- | --- |
| Go from editing to talking to Claude | `Ctrl+l` |
| Go from Claude back to the editor | `Ctrl+h` |
| Open/close the file explorer | `<Space>e` |
| Go to the explorer and back | `Ctrl+h` / `Ctrl+l` |
| Pop out to a shell to run tests | `Alt+2`, and `Alt+1` to come back |

### Controlling the panes

Note which layer you're addressing — tmux commands need the `Ctrl+Space`
prefix first, nvim commands don't.

| You want to… | Press | Layer |
| --- | --- | --- |
| Make one pane fullscreen (and back) | `Ctrl+Space` then `z` | tmux |
| Make the claude pane wider/narrower | `Ctrl+Space` then `H` / `L` | tmux |
| Add another terminal pane | `Ctrl+Space` then `\|` or `-` | tmux |
| Close a terminal pane | `exit` or `Ctrl+d` | tmux |
| Split the editor to see two files | `Ctrl+w` then `v` (or `s`) | nvim |
| Resize an nvim split | `Ctrl` + arrow keys | nvim |
| Close an nvim split | `:q` | nvim |
| Add a new tmux window | `Ctrl+Space` then `c` | tmux |

`Ctrl+Space` then `z` is the one to remember. When the agent is writing a long
answer, zoom its pane to full screen, read, then `z` again to snap back to the
split — no resizing, nothing lost.

---

## Two agents, one slot

`dev` starts **both** Claude Code and Codex, and keeps both running for as long
as the session lives. Only one is ever on screen: the other waits in window 9,
named after itself so the status bar always tells you who is on the bench.

```
1:code  2:shell  9:codex                        claude  13:16
   └── nvim │ claude                                └── the live one
                    Alt+a
1:code  2:shell  9:claude                        codex   13:16
   └── nvim │ codex
```

**`Alt+a` trades their places.** Under the hood that's tmux's `swap-pane`, not
a restart — neither process is signalled, so both keep their entire
conversation, their scrollback, and whatever they were halfway through. Ask
Claude to plan, `Alt+a`, have Codex implement, `Alt+a`, come back to Claude
with the plan still on its screen.

Splitting the column in two would have been the obvious alternative, and it's
worse: two panes of thirty columns each are too narrow to read a diff in. One
full-height slot with a toggle beats two cramped ones.

Only want one agent? `DEV_AGENTS="claude" dev` — no bench window is created and
`Alt+a` does nothing.

Neither agent is installed by `install.sh` — they authenticate per machine and
release far faster than anything else here, so pinning them would age badly. A
missing one leaves a pane saying so instead of breaking the layout. Codex is
`npm i -g @openai/codex`.

### Handing work over

The two agents can't see each other's conversation, so the handoff is a file
they both read.

`Ctrl+Space` then `a` asks the live agent to write `.dev/handoff.md`: the goal,
what's done, what's left, decisions and their reasoning, dead ends already
ruled out. It's written for a reader with no memory of the conversation, so
concrete paths rather than "the changes we discussed".

That also arms the other half. The **next** `Alt+a` drops "read
`.dev/handoff.md` and pick up where it leaves off" into the incoming agent's
prompt — waiting, not submitted, so you can add a steer before you press
Enter. It fires once and then disarms; plain swaps stay silent.

`.dev/` is added to `.git/info/exclude` on first use, so the notes stay out of
git without touching a `.gitignore` that belongs to the project rather than to
your workspace.

### One set of project rules

Claude Code reads `CLAUDE.md`; Codex reads `AGENTS.md`. Keeping two files in
sync by hand is how they drift. Put the real content in `AGENTS.md` and make
`CLAUDE.md` a single line:

```
@AGENTS.md
```

Claude Code follows that import, so both agents work from the same rules and
there is only ever one file to edit.

---

## Sending the agent what you're looking at

Describing a file out loud — "the telemetry index, the export block near the
top" — is slower than pointing at it, and the agent still has to go find it.
These keys point at it.

| Key | Sends |
| --- | --- |
| `Space` `af` | `@packages/telemetry/src/index.ts` — the current file |
| `Space` `al` | the current file + the cursor line |
| `Space` `al` *(in visual mode)* | the current file + the selected range, `L12-40` |
| `Space` `ay` *(in visual mode)* | the selected code itself, fenced and labelled |
| `Space` `ab` | every file you have open |
| `Space` `ad` | every file changed since HEAD, new files included |

And the three that move you rather than text:

| Key | Does |
| --- | --- |
| `Space` `aa` | Jump to the agent pane |
| `Space` `as` | Swap the agents — same as `Alt+a` |
| `Space` `ah` | Hand off — same as `Ctrl+Space` `a` |

**Nothing is ever submitted for you.** The text lands in the agent's prompt box
and stops there, so you type the actual question after it and press Enter
yourself. Select three functions, `Space` `al`, type "why does this leak?",
Enter.

`ay` is the one to reach for when the code matters more than its address —
a snippet you're about to rewrite past recognition, or something in a scratch
buffer that has no path worth sending.

Because it works by pasting into the pane rather than by talking to any
particular agent's API, all of it behaves identically whichever agent is on
screen — including the next one you decide to try. `bin/agent` is the whole
bridge, and `agent --help` documents it.

---

## Cheat sheet

**Lost?** Press `Space` in normal mode and wait — which-key pops up a menu of
every shortcut. `:q!` gets you out of a file without saving.

### How to read the keys

| Written | Means |
| --- | --- |
| `Ctrl+h` | Hold Ctrl and press h — **at the same time** |
| `Space` `e` | Tap Space, let go, then press e — **one after the other** |
| `Ctrl+Space` `z` | Tap the tmux prefix, let go, then press z |
| `H` | Shift+h — a capital letter always means Shift |
| `dw` | Just press d, then w |

Two boxes side by side always mean a sequence. One box means a chord.

Vim's own docs (and the which-key popup) use a terser shorthand you'll run
into everywhere else:

| Shorthand | Is |
| --- | --- |
| `<C-h>` | Ctrl+h |
| `<M-l>` or `<A-l>` | Alt+l — "M" is for Meta, the old name for the Alt key |
| `<S-Tab>` | Shift+Tab |
| `<CR>` | Enter — "carriage return" |
| `<leader>` | Space, in this config |

### Modes — the thing to understand first

Vim is *modal*: the same key does different things depending on the mode. You
start in **Normal** mode, where letters are commands, not text. The current
mode shows in the bottom-left of the status line.

| Mode | Enter with | Leave with | What keys do |
| --- | --- | --- | --- |
| Normal | `Esc` | — | Commands: `d` deletes, `y` copies |
| Insert | `i` `a` `o` … | `Esc` | Type text normally |
| Visual | `v` `V` `Ctrl+v` | `Esc` | Select, then act on the selection |
| Command | `:` | `Esc` or `Enter` | `:w`, `:q`, `:%s/…` |

### Getting into insert mode

| Key | Starts typing… |
| --- | --- |
| `i` / `a` | before / after the cursor |
| `I` / `A` | at start / end of the line |
| `o` / `O` | on a new line below / above |
| `ciw` | replacing the word under the cursor |

### Moving inside a file

| Key | Does |
| --- | --- |
| `h` `j` `k` `l` | Left, down, up, right |
| `w` / `b` | Forward / back one word |
| `0` / `^` / `$` | Start of line / first non-blank / end of line |
| `gg` / `G` | Top / bottom of file |
| `42G` | Jump to line 42 |
| `Ctrl+d` / `Ctrl+u` | Half page down / up |
| `{` / `}` | Previous / next blank line — moves by paragraph |
| `%` | Jump to the matching bracket |
| `f<char>` / `;` | Jump to next `<char>` on the line / repeat |
| `*` | Jump to the next occurrence of the word under the cursor |

### Editing

The grammar is **operator + motion**: `d` (delete) + `w` (word) = `dw`. Numbers
multiply — `3dw` deletes three words. This composes, which is the whole point.

| Key | Does |
| --- | --- |
| `x` | Delete character |
| `dd` / `yy` | Delete / copy (yank) the whole line |
| `dw` / `d$` | Delete to end of word / end of line |
| `ciw` / `diw` | Change / delete inner word |
| `ci"` / `ci(` | Change inside quotes / parens — works for `[ { < ' ` too |
| `p` / `P` | Paste after / before the cursor |
| `u` / `Ctrl+r` | Undo / redo |
| `.` | Repeat the last change — the highest-value key in Vim |
| `>>` / `<<` | Indent / dedent line |
| `gcc` / `gc` | Comment line / selection |
| `J` | Join this line with the next |

### Search and replace

| Key | Does |
| --- | --- |
| `/text` then `Enter` | Search forward — `n` next, `N` previous |
| `?text` | Search backward |
| `:%s/old/new/g` | Replace everywhere in the file |
| `:%s/old/new/gc` | Same, but confirm each one |
| `Space` `sr` | Project-wide search and replace (grug-far) |
| `:noh` | Clear the search highlight |

### Saving and quitting

| Key | Does |
| --- | --- |
| `Ctrl+s` | Save — works from insert mode too |
| `:w` / `:q` | Write / quit |
| `:wq` or `:x` | Save and quit |
| `:q!` | Quit, discarding changes |
| `Space` `qq` | Quit everything |

If `Ctrl+s` ever freezes the terminal, that's XON/XOFF flow control — press `Ctrl+q`
to unfreeze, and add `stty -ixon` to your `~/.zshrc` to stop it recurring.

### Files, panes and windows

See [Navigating the workspace](#navigating-the-workspace) for how these fit
together.

| Key | Does |
| --- | --- |
| `Ctrl+h` `Ctrl+j` `Ctrl+k` `Ctrl+l` | Move between **panes and splits** — crosses the nvim/tmux boundary |
| `Alt+1` / `Alt+2` | Jump to tmux window `code` / `shell` |
| `Alt+h` / `Alt+l` | Previous / next tmux window |
| `Space` `e` | Toggle the file explorer |
| `Space` `Space` | Find file in project |
| `Space` `/` | Grep across the project |
| `Space` `,` | Switch buffer |
| `Space` `bd` | Close current buffer |
| `Ctrl+w` `s` / `Ctrl+w` `v` | Split the nvim window horizontally / vertically |

### The file explorer

`Space` `e` toggles it. It's a picker rather than a buffer, so `Ctrl+h` / `Ctrl+l`
move in and out of it as usual, and it can do full file management — you rarely
need to drop to a shell to move something.

| Key | Does |
| --- | --- |
| `l` / `h` | Open the file, or expand the directory / collapse it |
| `Tab` | Select the item under the cursor — press it again on more items to select several |
| `a` | Add a file — end the name with `/` to make a directory instead |
| `r` | Rename |
| `d` | Delete |
| `c` | Copy the selection into the directory at the cursor |
| `m` | Move the selection into the directory at the cursor |
| `y` / `p` | Yank the paths to a register / paste those files in |
| `H` / `I` | Toggle hidden (dotfiles) / gitignored files |
| `Space` `/` | Grep inside the directory at the cursor |

**Cut and paste is `Tab` then `m`.** Select the files, move the cursor to the
destination directory, press `m`, confirm the prompt. `c` is the identical
gesture for copy. The destination is always the directory the cursor sits on —
if the cursor is on a *file*, it's that file's directory.

With nothing selected those two keys fall back to single-item behaviour: `m`
renames, and `c` asks for a path to copy to — handy for duplicating a file next
to itself.

`y` and `p` are the version that crosses windows. `y` writes the paths into the
`+` register, so you can `p` them into another directory, another nvim, or paste
them as plain text anywhere else.

Hidden and gitignored files (`.env`, `.github/`) are shown by default — that's
the `hidden` / `ignored` pair in `nvim/lua/plugins/snacks.lua`. Toggle them off
with `H` / `I` when a `node_modules` drowns out the tree. `.git/` stays hidden
either way.

### Agents

See [Two agents, one slot](#two-agents-one-slot) and [Sending the agent what
you're looking at](#sending-the-agent-what-youre-looking-at).

| Key | Does |
| --- | --- |
| `Alt+a` | Swap the live and benched agent |
| `Ctrl+Space` `a` | Write a handoff note, and arm the next swap to deliver it |
| `Space` `af` / `al` / `ay` | Send the file / the line or selection / the selected code |
| `Space` `ab` / `ad` | Send all open files / all files changed since HEAD |
| `Space` `aa` | Jump to the agent pane |

### Code / LSP

| Key | Does |
| --- | --- |
| `gd` | Go to definition |
| `gr` | Find references |
| `K` | Hover docs |
| `Space` `ca` | Code action |
| `Space` `cr` | Rename symbol |
| `Space` `cf` | Format |
| `]d` / `[d` | Next / previous diagnostic |
| `Space` `xx` | Diagnostics list |

### Git / admin

| Key | Does |
| --- | --- |
| `Space` `uC` | Browse colourschemes with live preview |
| `Space` `gg` | lazygit |
| `Space` `l` | Plugin manager (Lazy) |
| `Space` `cm` | LSP installer (Mason) |
| `Space` `qq` | Quit everything |

### tmux (after `Ctrl+Space`)

| Key | Does |
| --- | --- |
| `a` | Ask the live agent for a handoff note |
| `z` | Zoom the current pane fullscreen — toggle |
| `\|` / `-` | Split vertical / horizontal |
| `c` | New window |
| `1`–`9` | Jump to window (or just `Alt+1`…`Alt+9`, no prefix) |
| `l` | Toggle to the last window |
| `w` | Interactive window picker |
| `d` | Detach (leaves everything running) |
| `H` `J` `K` `L` | Resize the current pane |
| `[` | Copy mode — `v` select, `y` yank, `q` quit |
| `r` | Reload tmux.conf |

Stuck? `:checkhealth` in nvim reports what's broken or missing.

---

## Layout

```
install.sh          the one script; idempotent, pins every version
nvim/               -> symlinked to ~/.config/nvim
  init.lua
  lazy-lock.json    exact plugin commits — this is what makes machines match
  lua/config/       options, keymaps, autocmds, lazy bootstrap
    agent.lua       the editor half of the agent bridge
  lua/plugins/      your plugin overrides
tmux/tmux.conf      -> symlinked to ~/.tmux.conf
bin/dev             -> symlinked to ~/.local/bin/dev
bin/agent           -> symlinked to ~/.local/bin/agent
```

Everything in `bin/` is symlinked, so dropping a new script in there is all it
takes to have it on PATH on every machine.

Configs are **symlinked**, not copied. Editing `~/.config/nvim/...` edits this
repo directly, so a tweak you make on any machine is immediately a diff you
can commit rather than something stranded on one box.

---

## Why not `apt install neovim`?

Distro packages lag hard and disagree with each other — Debian 13 ships
0.10.4, Ubuntu 24.04 ships 0.9.5, and current LazyVim wants 0.11.2+. Since
the goal is *the same environment everywhere*, `install.sh` pins an exact
official release (`NVIM_VERSION` at the top of the script) and installs the
tarball to `~/.local/share/nvim-dist/<version>` with a symlink at
`~/.local/bin/nvim`. Only the system packages need root.

Plugins are pinned the same way: `install.sh` runs `Lazy! restore`, which
installs the exact commits in `lazy-lock.json`.

## Updating

```bash
# in nvim: press Space then l, then U to update plugins, then commit the new lockfile
git add nvim/lazy-lock.json && git commit -m "chore: update plugins"

# to move to a newer neovim, edit NVIM_VERSION in install.sh, then
./install.sh
```

Push, then re-run `install.sh` on the other machines to bring them in line.

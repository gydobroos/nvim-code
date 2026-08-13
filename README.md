# nvim-code

A keyboard-driven agentic workspace: Neovim + tmux + Claude Code, set up
identically on every machine by one script.

```
┌───────────────────────────┬────────────────────┐
│  nvim                     │  claude            │
│  ├─ explorer  <leader>e   │                    │
│  └─ editor                │                    │
└───────────────────────────┴────────────────────┘
     tmux window "code" — C-h / C-l crosses the border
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

## Keys

Leader is `<Space>`. tmux prefix is `Ctrl+Space`.

### Moving around

| Key | Does |
| --- | --- |
| `C-h` `C-j` `C-k` `C-l` | Move between **panes** — works across the nvim/tmux boundary |
| `M-h` / `M-l` | Previous / next **window** (no prefix) |
| `M-1` … `M-9` | Jump straight to a window (no prefix) |
| `<leader>e` | Toggle the file explorer |
| `<leader><space>` | Find file in project |
| `<leader>/` | Grep across the project |
| `<leader>,` | Switch buffer |
| `<leader>bd` | Close current buffer |

### Editing / LSP

| Key | Does |
| --- | --- |
| `gd` | Go to definition |
| `gr` | Find references |
| `K` | Hover docs |
| `<leader>ca` | Code action |
| `<leader>cr` | Rename symbol |
| `<leader>cf` | Format |
| `]d` / `[d` | Next / previous diagnostic |
| `<leader>xx` | Diagnostics list |

### Git / admin

| Key | Does |
| --- | --- |
| `<leader>gg` | lazygit |
| `<leader>l` | Plugin manager (Lazy) |
| `<leader>cm` | LSP installer (Mason) |
| `<leader>qq` | Quit everything |

### tmux (after `Ctrl+Space`)

| Key | Does |
| --- | --- |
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
  lua/plugins/      your plugin overrides
tmux/tmux.conf      -> symlinked to ~/.tmux.conf
bin/dev             -> symlinked to ~/.local/bin/dev
```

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
# in nvim: <leader>l then U to update plugins, then commit the new lockfile
git add nvim/lazy-lock.json && git commit -m "chore: update plugins"

# to move to a newer neovim, edit NVIM_VERSION in install.sh, then
./install.sh
```

Push, then re-run `install.sh` on the other machines to bring them in line.

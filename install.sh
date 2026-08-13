#!/usr/bin/env bash
# install.sh — set up the neovim + tmux agentic workspace on a fresh machine.
#
# Usage, on a machine that already has the repo:
#
#     ./install.sh
#
# Usage, on a brand new server:
#
#     curl -fsSL https://raw.githubusercontent.com/<you>/dotfiles/main/install.sh | bash
#
# The script is idempotent — running it twice is safe and the second run is
# mostly a no-op. It never overwrites an existing config without first moving
# it aside to a timestamped backup.

set -euo pipefail

# ---------------------------------------------------------------------------
# Configuration
# ---------------------------------------------------------------------------

# Pinned so that every machine ends up on the identical neovim build. Bump this
# deliberately, not accidentally — that's the whole point of pinning.
NVIM_VERSION="${NVIM_VERSION:-v0.12.4}"

# Where the dotfiles repo lives. If you run this script from inside a checkout,
# that checkout is used. Otherwise the repo is cloned here.
DOTFILES_DIR="${DOTFILES_DIR:-$HOME/.dotfiles}"
DOTFILES_REPO="${DOTFILES_REPO:-}"

# Everything user-level installs under ~/.local, so no root is needed beyond
# the system package step.
PREFIX="$HOME/.local"
NVIM_DIST="$PREFIX/share/nvim-dist"
BIN_DIR="$PREFIX/bin"

STAMP="$(date +%Y%m%d-%H%M%S)"

# ---------------------------------------------------------------------------
# Output helpers
# ---------------------------------------------------------------------------
if [[ -t 1 ]]; then
  C_BLUE=$'\033[34m'; C_GREEN=$'\033[32m'; C_YELLOW=$'\033[33m'
  C_RED=$'\033[31m'; C_DIM=$'\033[2m'; C_OFF=$'\033[0m'
else
  C_BLUE=""; C_GREEN=""; C_YELLOW=""; C_RED=""; C_DIM=""; C_OFF=""
fi

step() { printf '\n%s==>%s %s\n' "$C_BLUE" "$C_OFF" "$*"; }
ok()   { printf '  %s✓%s %s\n' "$C_GREEN" "$C_OFF" "$*"; }
skip() { printf '  %s·%s %s%s%s\n' "$C_DIM" "$C_OFF" "$C_DIM" "$*" "$C_OFF"; }
warn() { printf '  %s!%s %s\n' "$C_YELLOW" "$C_OFF" "$*"; }
die()  { printf '\n%serror:%s %s\n' "$C_RED" "$C_OFF" "$*" >&2; exit 1; }

have() { command -v "$1" >/dev/null 2>&1; }

# Temp dirs are registered here and cleaned up on exit. (A `trap ... RETURN`
# inside a function is NOT function-scoped in bash unless functrace is set — it
# stays installed and fires on every later return, so we use EXIT instead.)
_tmpdirs=()
cleanup() {
  local d
  for d in ${_tmpdirs[@]+"${_tmpdirs[@]}"}; do
    [[ -n "$d" && -d "$d" ]] && rm -rf "$d"
  done
}
trap cleanup EXIT

# ---------------------------------------------------------------------------
# 1. System packages
# ---------------------------------------------------------------------------
# Deliberately NOT installing neovim from the package manager: distro packages
# lag badly (Debian 13 ships 0.10.4, Ubuntu 24.04 ships 0.9.5) and each distro
# ships a different one, which defeats the goal of an identical setup
# everywhere. We take the official release tarball in step 2 instead.

sudo_cmd() {
  if [[ "$(id -u)" -eq 0 ]]; then
    "$@"
  elif have sudo; then
    sudo "$@"
  else
    die "need root (or sudo) to install system packages, and neither is available"
  fi
}

install_packages() {
  step "Installing system packages"

  # Set SKIP_PACKAGES=1 to skip this step — useful when re-running on a machine
  # whose deps are already in place, or where you have no sudo rights.
  if [[ "${SKIP_PACKAGES:-0}" == "1" ]]; then
    skip "SKIP_PACKAGES=1 — leaving system packages alone"
    return
  fi

  # Optional packages are installed one at a time and allowed to fail, because
  # availability varies by distro release (lazygit, for instance, is in Debian
  # 13 and Arch but not in the Ubuntu 22.04/24.04 repos). A missing optional
  # package costs you one keybinding, not the whole install.
  local optional=(lazygit)

  if have apt-get; then
    # ncurses-term      -> provides the tmux-256color terminfo entry
    # build-essential   -> compiler for treesitter parsers
    # nodejs/npm        -> required by many language servers Mason installs
    local pkgs=(
      git curl wget unzip ca-certificates
      build-essential cmake
      ripgrep fd-find fzf
      tmux ncurses-term
      nodejs npm
    )
    sudo_cmd apt-get update -qq
    DEBIAN_FRONTEND=noninteractive sudo_cmd apt-get install -y -qq "${pkgs[@]}"
    ok "apt packages installed"
    install_optional apt-get "${optional[@]}"

  elif have dnf; then
    sudo_cmd dnf install -y -q \
      git curl wget unzip ca-certificates gcc gcc-c++ make cmake \
      ripgrep fd-find fzf tmux ncurses nodejs npm
    ok "dnf packages installed"
    install_optional dnf "${optional[@]}"

  elif have pacman; then
    sudo_cmd pacman -Sy --needed --noconfirm \
      git curl wget unzip ca-certificates base-devel cmake \
      ripgrep fd fzf tmux ncurses nodejs npm
    ok "pacman packages installed"
    install_optional pacman "${optional[@]}"

  else
    warn "unknown package manager — install the deps manually:"
    warn "  git curl unzip a C compiler cmake ripgrep fd fzf tmux nodejs npm"
  fi
}

install_optional() {
  local mgr="$1"; shift
  local pkg
  for pkg in "$@"; do
    if have "$pkg"; then
      skip "$pkg already installed"
      continue
    fi
    case "$mgr" in
      apt-get) DEBIAN_FRONTEND=noninteractive sudo_cmd apt-get install -y -qq "$pkg" >/dev/null 2>&1 ;;
      dnf)     sudo_cmd dnf install -y -q "$pkg" >/dev/null 2>&1 ;;
      pacman)  sudo_cmd pacman -S --needed --noconfirm "$pkg" >/dev/null 2>&1 ;;
    esac && ok "$pkg installed" || warn "$pkg unavailable on this distro — skipping (optional)"
  done
}

# Debian/Ubuntu ship the fd binary as `fdfind` because of a name clash. The
# fuzzy finders look for `fd`, so bridge the two.
link_fd() {
  if ! have fd && have fdfind; then
    mkdir -p "$BIN_DIR"
    ln -sf "$(command -v fdfind)" "$BIN_DIR/fd"
    ok "linked fdfind -> $BIN_DIR/fd"
  fi
}

# ---------------------------------------------------------------------------
# 2. Neovim, from the official release tarball
# ---------------------------------------------------------------------------
install_neovim() {
  step "Installing neovim $NVIM_VERSION"

  local arch asset
  case "$(uname -m)" in
    x86_64|amd64)  arch="x86_64" ;;
    aarch64|arm64) arch="arm64" ;;
    *) die "unsupported architecture: $(uname -m)" ;;
  esac
  asset="nvim-linux-${arch}.tar.gz"

  local dest="$NVIM_DIST/$NVIM_VERSION"
  if [[ -x "$dest/bin/nvim" ]]; then
    skip "already present at $dest"
  else
    local url="https://github.com/neovim/neovim/releases/download/${NVIM_VERSION}"
    local tmp; tmp="$(mktemp -d)"
    _tmpdirs+=("$tmp")

    curl -fsSL "$url/$asset" -o "$tmp/$asset" \
      || die "download failed: $url/$asset"

    # Verify the checksum published alongside the release. Neovim does not
    # currently ship per-asset .sha256sum files, so this usually just warns —
    # it's here so verification kicks in automatically if they ever start.
    if curl -fsSL "$url/${asset}.sha256sum" -o "$tmp/${asset}.sha256sum" 2>/dev/null; then
      ( cd "$tmp" && sha256sum -c "${asset}.sha256sum" >/dev/null 2>&1 ) \
        || die "checksum mismatch for $asset — refusing to install"
      ok "checksum verified"
    else
      warn "no published checksum for $asset — skipping verification"
    fi

    mkdir -p "$dest"
    # The tarball contains a top-level nvim-linux-<arch>/ directory; strip it.
    tar -xzf "$tmp/$asset" -C "$dest" --strip-components=1
    ok "extracted to $dest"
  fi

  mkdir -p "$BIN_DIR"
  ln -sfn "$dest/bin/nvim" "$BIN_DIR/nvim"
  ok "linked $BIN_DIR/nvim -> $NVIM_VERSION"
}

# ---------------------------------------------------------------------------
# 3. The dotfiles repo itself
# ---------------------------------------------------------------------------
resolve_dotfiles() {
  step "Locating dotfiles"

  # If this script sits inside a checkout that has the expected layout, use it.
  local self_dir
  self_dir="$(cd "$(dirname "${BASH_SOURCE[0]:-$0}")" && pwd)" 2>/dev/null || self_dir=""

  if [[ -n "$self_dir" && -d "$self_dir/nvim" && -f "$self_dir/tmux/tmux.conf" ]]; then
    DOTFILES_DIR="$self_dir"
    ok "using checkout at $DOTFILES_DIR"
    return
  fi

  # Otherwise we were piped from curl — we need a repo URL to clone.
  [[ -n "$DOTFILES_REPO" ]] \
    || die "run this from a checkout, or set DOTFILES_REPO=https://github.com/<you>/dotfiles"

  if [[ -d "$DOTFILES_DIR/.git" ]]; then
    git -C "$DOTFILES_DIR" pull --ff-only --quiet
    ok "updated $DOTFILES_DIR"
  else
    git clone --quiet "$DOTFILES_REPO" "$DOTFILES_DIR"
    ok "cloned into $DOTFILES_DIR"
  fi
}

# ---------------------------------------------------------------------------
# 4. Symlink configs into place
# ---------------------------------------------------------------------------
# Symlinks rather than copies: editing ~/.config/nvim/... edits the repo, so
# your changes are already staged for commit rather than stranded on one box.
link() {
  local src="$1" dst="$2"

  if [[ -L "$dst" ]]; then
    if [[ "$(readlink -f "$dst")" == "$(readlink -f "$src")" ]]; then
      skip "$dst already linked"
      return
    fi
    rm -f "$dst"
  elif [[ -e "$dst" ]]; then
    mv "$dst" "$dst.bak.$STAMP"
    warn "moved existing $dst -> $dst.bak.$STAMP"
  fi

  mkdir -p "$(dirname "$dst")"
  ln -sfn "$src" "$dst"
  ok "$dst -> $src"
}

link_configs() {
  step "Linking configuration"
  link "$DOTFILES_DIR/nvim"           "$HOME/.config/nvim"
  link "$DOTFILES_DIR/tmux/tmux.conf" "$HOME/.tmux.conf"

  mkdir -p "$BIN_DIR"
  chmod +x "$DOTFILES_DIR/bin/"* 2>/dev/null || true
  local f
  for f in "$DOTFILES_DIR/bin/"*; do
    [[ -f "$f" ]] && link "$f" "$BIN_DIR/$(basename "$f")"
  done
}

# ---------------------------------------------------------------------------
# 5. Make sure ~/.local/bin is on PATH
# ---------------------------------------------------------------------------
ensure_path() {
  step "Checking PATH"

  if [[ ":$PATH:" == *":$BIN_DIR:"* ]]; then
    skip "$BIN_DIR already on PATH"
    return
  fi

  local line='export PATH="$HOME/.local/bin:$PATH"'
  local rc added=0
  for rc in "$HOME/.bashrc" "$HOME/.zshrc"; do
    [[ -f "$rc" ]] || continue
    if ! grep -qF "$BIN_DIR" "$rc" && ! grep -qF '$HOME/.local/bin' "$rc"; then
      printf '\n# added by dotfiles install.sh\n%s\n' "$line" >> "$rc"
      ok "added to $(basename "$rc")"
      added=1
    fi
  done
  [[ $added -eq 1 ]] && warn "open a new shell (or 'source ~/.zshrc') for PATH to take effect"
  export PATH="$BIN_DIR:$PATH"
}

# ---------------------------------------------------------------------------
# 6. Install the neovim plugins
# ---------------------------------------------------------------------------
# `Lazy! restore` installs the exact commits recorded in lazy-lock.json, which
# is what makes two machines genuinely identical rather than merely similar.
# On the very first run there's no lockfile yet, so we sync and one gets
# written — commit it afterwards.
bootstrap_plugins() {
  step "Installing neovim plugins"

  local cmd="restore"
  if [[ ! -f "$DOTFILES_DIR/nvim/lazy-lock.json" ]]; then
    cmd="sync"
    warn "no lazy-lock.json yet — syncing latest, commit the lockfile afterwards"
  fi

  # `|| true` because lazy.nvim exits non-zero on cosmetic warnings.
  "$BIN_DIR/nvim" --headless "+Lazy! $cmd" +qa 2>&1 | tail -n 5 || true
  ok "plugins installed"
}

# ---------------------------------------------------------------------------
# 7. Summary
# ---------------------------------------------------------------------------
summary() {
  step "Done"
  printf '  neovim  %s\n' "$("$BIN_DIR/nvim" --version | head -1)"
  printf '  tmux    %s\n' "$(tmux -V 2>/dev/null || echo 'not found')"
  printf '\n'
  printf '  Start a workspace:  %sdev%s   (or  %sdev ~/some/project%s)\n' "$C_GREEN" "$C_OFF" "$C_GREEN" "$C_OFF"
  printf '\n'
  printf '  %sOne manual step this script cannot do for you:%s\n' "$C_YELLOW" "$C_OFF"
  printf '  install a Nerd Font on the machine running your *terminal* and select\n'
  printf '  it there, or every icon renders as a hollow box.\n'
  printf '  https://www.nerdfonts.com/font-downloads (JetBrainsMono Nerd Font is a good default)\n'
}

# ---------------------------------------------------------------------------
main() {
  install_packages
  link_fd
  install_neovim
  resolve_dotfiles
  link_configs
  ensure_path
  bootstrap_plugins
  summary
}

main "$@"

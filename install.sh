#!/usr/bin/env bash
# Dotfiles installer — symlinks files from this repo into $HOME.
# Usage:
#   ./install.sh           # symlink everything (backs up existing files to ~/.dotfiles-backup-<ts>)
#   ./install.sh --dry-run # show what would happen
#   ./install.sh --brew    # also run `brew bundle` after linking
#   ./install.sh --headless [--brew]  # shell, git and nvim only, from headless/
set -euo pipefail

DOTFILES_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SRC="$DOTFILES_DIR/home"
DEST="$HOME"
BACKUP="$HOME/.dotfiles-backup-$(date +%Y%m%d-%H%M%S)"

DRY_RUN=0
DO_BREW=0
HEADLESS=0
BREWFILE="$DOTFILES_DIR/Brewfile"
for arg in "$@"; do
  case "$arg" in
    --dry-run) DRY_RUN=1 ;;
    --brew)    DO_BREW=1 ;;
    --headless) HEADLESS=1; SRC="$DOTFILES_DIR/headless/home"; BREWFILE="$DOTFILES_DIR/headless/Brewfile" ;;
    -h|--help) sed -n '2,7p' "$0"; exit 0 ;;
  esac
done

log() { printf '\033[1;34m[dotfiles]\033[0m %s\n' "$*"; }

# Ensure submodules are initialized — Vundle and alacritty themes live there.
if [ -f "$DOTFILES_DIR/.gitmodules" ] && [ "$DRY_RUN" -eq 0 ] && [ "$HEADLESS" -eq 0 ]; then
  if command -v git >/dev/null 2>&1; then
    (cd "$DOTFILES_DIR" && git submodule update --init --recursive --quiet) && log "submodules ready"
  fi
fi

link_one() {
  local src="$1" rel="$2"
  local dst="$DEST/$rel"
  mkdir -p "$(dirname "$dst")"
  if [ -L "$dst" ] && [ "$(readlink "$dst")" = "$src" ]; then
    log "ok    $rel"
    return
  fi
  if [ -e "$dst" ] || [ -L "$dst" ]; then
    if [ "$DRY_RUN" -eq 1 ]; then
      log "would back up + link $rel"
      return
    fi
    mkdir -p "$BACKUP/$(dirname "$rel")"
    mv "$dst" "$BACKUP/$rel"
    log "backed up $rel -> $BACKUP/$rel"
  fi
  if [ "$DRY_RUN" -eq 1 ]; then
    log "would link $rel"
  else
    ln -s "$src" "$dst"
    log "linked $rel"
  fi
}

# Top-level dotfiles in home/
while IFS= read -r -d '' f; do
  rel="${f#$SRC/}"
  link_one "$f" "$rel"
done < <(find "$SRC" -mindepth 1 -maxdepth 1 ! -name '.config' -print0)

# .config subdirs — link each subdir individually so existing ~/.config stays usable
if [ -d "$SRC/.config" ]; then
  while IFS= read -r -d '' d; do
    rel=".config/$(basename "$d")"
    link_one "$d" "$rel"
  done < <(find "$SRC/.config" -mindepth 1 -maxdepth 1 -print0)
fi

# A sleeping Mac drops off Tailscale and Rex. Plugged-in settings only, so laptops still sleep on battery.
if [ "$HEADLESS" -eq 1 ] && [ "$DRY_RUN" -eq 0 ]; then
  ac_sleep="$(pmset -g custom | awk '/^AC Power/{ac=1;next} /^[^ ]/{ac=0} ac && $1=="sleep"{print $2}')"
  if [ "$ac_sleep" = 0 ]; then
    log "ok    stays awake while plugged in"
  elif [ -t 0 ]; then
    log "keeping this Mac awake while plugged in (needs your password)…"
    sudo pmset -c sleep 0
    sudo pmset -c autorestart 1 || log "autorestart not supported here, skipped"
  else
    log "sleep unchanged: run this in a terminal: sudo pmset -c sleep 0 autorestart 1"
  fi
fi

if [ "$HEADLESS" -eq 1 ] && [ "$DRY_RUN" -eq 0 ]; then
  PACK="$HOME/.local/share/nvim/site/pack/headless/start"
  mkdir -p "$PACK"
  nvim_plugin() { # repo, extra clone args
    local dir="$PACK/$(basename "$1")"
    [ -d "$dir" ] || git clone --quiet --depth 1 "${@:2}" "https://github.com/$1" "$dir"
  }
  nvim_plugin preservim/nerdtree
  nvim_plugin chriskempson/base16-vim
  nvim_plugin neoclide/coc.nvim --branch release
  log "nvim plugins ready"
fi

if [ "$DO_BREW" -eq 1 ] && [ "$DRY_RUN" -eq 0 ]; then
  [ -x /opt/homebrew/bin/brew ] && eval "$(/opt/homebrew/bin/brew shellenv)"
  if ! command -v brew >/dev/null 2>&1; then
    log "installing Homebrew…"
    /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
    eval "$(/opt/homebrew/bin/brew shellenv)" # not on PATH yet on a new Mac
  fi
  log "running brew bundle…"
  brew bundle --file="$BREWFILE"
  if [ "$HEADLESS" -eq 1 ]; then
    log "installing Node 22…"
    mkdir -p "$HOME/.nvm"
    NVM_DIR="$HOME/.nvm" bash -c '. /opt/homebrew/opt/nvm/nvm.sh --no-use && nvm install 22 && nvm alias default 22'
  fi
fi

log "done. backups (if any) in $BACKUP"

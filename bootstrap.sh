#!/usr/bin/env bash
set -euo pipefail

DOTFILES_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BACKUP_DIR="$HOME/dotfiles-backup-$(date +%Y%m%d-%H%M%S)"

log() {
  printf "\n==> %s\n" "$*"
}

warn() {
  printf "\n[WARN] %s\n" "$*" >&2
}

backup_path() {
  local path="$1"

  if [ -e "$path" ] || [ -L "$path" ]; then
    mkdir -p "$BACKUP_DIR"
    echo "Backing up $path"
    mv "$path" "$BACKUP_DIR/"
  fi
}

link_file() {
  local source="$1"
  local target="$2"

  if [ ! -e "$source" ] && [ ! -L "$source" ]; then
    warn "Missing source: $source"
    return
  fi

  backup_path "$target"
  mkdir -p "$(dirname "$target")"
  ln -s "$source" "$target"
  echo "Linked $target -> $source"
}

install_homebrew_tools() {
  log "Checking Homebrew tools"

  if ! command -v brew >/dev/null 2>&1; then
    warn "Homebrew not found. Install from https://brew.sh, then rerun this script."
    return
  fi

  local formulae=(
    git
    zsh
    tmux
    fzf
  )

  local casks=(
    ghostty
  )

  for f in "${formulae[@]}"; do
    if brew list "$f" >/dev/null 2>&1; then
      echo "$f already installed"
    else
      brew install "$f"
    fi
  done

  for c in "${casks[@]}"; do
    if brew list --cask "$c" >/dev/null 2>&1; then
      echo "$c already installed"
    else
      brew install --cask "$c"
    fi
  done
}

install_prezto() {
  log "Installing Prezto"

  if [ ! -d "$HOME/.zprezto" ]; then
    git clone --recursive https://github.com/sorin-ionescu/prezto.git "$HOME/.zprezto"
  else
    echo "Prezto already exists at ~/.zprezto"
  fi

  mkdir -p "$HOME/.zprezto/runcoms"

  local runcoms=(
    zlogin
    zlogout
    zpreztorc
    zprofile
    zshenv
    zshrc
  )

  for rc in "${runcoms[@]}"; do
    local repo_file="$DOTFILES_DIR/zprezto/runcoms/$rc"
    local prezto_file="$HOME/.zprezto/runcoms/$rc"
    local home_link="$HOME/.$rc"

    if [ -e "$repo_file" ] || [ -L "$repo_file" ]; then
      link_file "$repo_file" "$prezto_file"
      link_file "$prezto_file" "$home_link"
    else
      echo "Skipping Prezto runcom: $rc"
    fi
  done
}

install_tmux() {
  log "Installing tmux config and plugins"

  link_file "$DOTFILES_DIR/tmux/tmux.conf" "$HOME/.tmux.conf"

  mkdir -p "$HOME/.tmux/plugins"

  if [ ! -d "$HOME/.tmux/plugins/tpm" ]; then
    git clone https://github.com/tmux-plugins/tpm "$HOME/.tmux/plugins/tpm"
  else
    echo "TPM already installed"
  fi

  if command -v tmux >/dev/null 2>&1; then
    local session_name="plugin-install-$(date +%s)"

    tmux new-session -d -s "$session_name" || true

    "$HOME/.tmux/plugins/tpm/bin/install_plugins" || {
      warn "Automatic tmux plugin install failed."
      warn "Open tmux and press: prefix + I"
    }

    tmux kill-session -t "$session_name" 2>/dev/null || true
  else
    warn "tmux not installed; skipping plugin install"
  fi
}

install_ghostty() {
  log "Installing Ghostty config"

  mkdir -p "$HOME/.config/ghostty"

  if [ -e "$DOTFILES_DIR/ghostty/config" ]; then
    link_file "$DOTFILES_DIR/ghostty/config" "$HOME/.config/ghostty/config"
  else
    warn "No Ghostty config found at $DOTFILES_DIR/ghostty/config"
  fi
}

install_optional_configs() {
  log "Installing optional configs"

  [ -e "$DOTFILES_DIR/zsh/p10k.zsh" ] && \
    link_file "$DOTFILES_DIR/zsh/p10k.zsh" "$HOME/.p10k.zsh"

  [ -e "$DOTFILES_DIR/fzf/fzf.zsh" ] && \
    link_file "$DOTFILES_DIR/fzf/fzf.zsh" "$HOME/.fzf.zsh"

  [ -d "$DOTFILES_DIR/kitty" ] && \
    link_file "$DOTFILES_DIR/kitty" "$HOME/.config/kitty"

  [ -d "$DOTFILES_DIR/yabai" ] && \
    link_file "$DOTFILES_DIR/yabai" "$HOME/.config/yabai"

  [ -d "$DOTFILES_DIR/skhd" ] && \
    link_file "$DOTFILES_DIR/skhd" "$HOME/.config/skhd"
}

set_default_shell() {
  log "Checking default shell"

  local zsh_path

  if command -v zsh >/dev/null 2>&1; then
    zsh_path="$(command -v zsh)"
  else
    warn "zsh not found"
    return
  fi

  if [ "$SHELL" = "$zsh_path" ]; then
    echo "Default shell already set to $zsh_path"
    return
  fi

  if ! grep -qx "$zsh_path" /etc/shells; then
    echo "$zsh_path" | sudo tee -a /etc/shells >/dev/null
  fi

  chsh -s "$zsh_path"
}

main() {
  install_homebrew_tools
  install_prezto
  install_tmux
  install_ghostty
  install_optional_configs
  set_default_shell

  log "Done"

  cat <<EOF

Backups, if any, were moved to:

  $BACKUP_DIR

Restart your terminal or run:

  exec zsh

For tmux plugins, if automatic install failed:

  tmux

Then press:

  Ctrl-b, then Shift-i

EOF
}

main "$@"

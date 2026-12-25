#!/usr/bin/env bash
set -euo pipefail

DOTFILES_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
OS="$(uname -s)"
LOCAL_GIT_CONFIG="$HOME/.gitconfig.local"

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'

info()  { echo -e "${GREEN}[INFO]${NC} $*"; }
warn()  { echo -e "${YELLOW}[WARN]${NC} $*"; }
error() { echo -e "${RED}[ERROR]${NC} $*"; }

link_file() {
    local src="$1"
    local dst="$2"
    local dst_dir
    dst_dir="$(dirname "$dst")"

    mkdir -p "$dst_dir"

    if [ -L "$dst" ]; then
        rm "$dst"
    elif [ -f "$dst" ]; then
        warn "Backing up existing $dst to ${dst}.bak"
        mv "$dst" "${dst}.bak"
    fi

    ln -s "$src" "$dst"
    info "Linked $src -> $dst"
}

setup_brew_path() {
    if command -v brew &>/dev/null; then
        return
    fi

    local brew_bin
    for brew_bin in /opt/homebrew/bin/brew /usr/local/bin/brew /home/linuxbrew/.linuxbrew/bin/brew; do
        if [ -x "$brew_bin" ]; then
            eval "$("$brew_bin" shellenv)"
            return
        fi
    done
}

# -------------------------------------------------------------------
# 1. Install packages (Homebrew on macOS, apt on Linux)
# -------------------------------------------------------------------
install_packages() {
    if [ "$OS" = "Darwin" ]; then
        setup_brew_path
        if ! command -v brew &>/dev/null; then
            warn "Homebrew not found, skipping package installation"
            return
        fi

        info "Installing packages via Homebrew..."

        local packages=(
            git
            git-lfs
            gh
            git-delta
            lazygit
            uv
            neovim
        )

        for pkg in "${packages[@]}"; do
            if brew list "$pkg" &>/dev/null; then
                info "$pkg already installed"
            else
                info "Installing $pkg..."
                brew install "$pkg"
            fi
        done
    elif command -v apt-get &>/dev/null; then
        local sudo_cmd=()
        if [ "$(id -u)" -ne 0 ]; then
            if command -v sudo &>/dev/null; then
                sudo_cmd=(sudo)
            else
                warn "Neither root nor sudo available, skipping apt package installation"
                return
            fi
        fi

        info "Updating apt package index..."
        "${sudo_cmd[@]}" apt-get update -qq

        local packages=(
            zsh
            curl
            git
            git-lfs
            neovim
            gh
            git-delta
            lazygit
        )

        local to_install=()
        local unavailable=()
        for pkg in "${packages[@]}"; do
            if dpkg -s "$pkg" &>/dev/null; then
                info "$pkg already installed"
            elif apt-cache show "$pkg" &>/dev/null; then
                to_install+=("$pkg")
            else
                unavailable+=("$pkg")
            fi
        done

        if [ "${#to_install[@]}" -gt 0 ]; then
            info "Installing packages via apt: ${to_install[*]}"
            "${sudo_cmd[@]}" apt-get install -y "${to_install[@]}"
        fi

        if [ "${#unavailable[@]}" -gt 0 ]; then
            warn "Not available in apt repos (install manually if needed): ${unavailable[*]}"
        fi

        if ! command -v uv &>/dev/null; then
            warn "uv not found (install with: curl -LsSf https://astral.sh/uv/install.sh | sh)"
        fi
    else
        warn "No supported package manager (brew/apt-get) found, skipping package installation"
    fi
}

# -------------------------------------------------------------------
# 2. Install Oh My Zsh
# -------------------------------------------------------------------
install_oh_my_zsh() {
    if [ -d "$HOME/.oh-my-zsh" ]; then
        info "Oh My Zsh already installed"
        return
    fi

    if ! command -v zsh &>/dev/null; then
        warn "zsh not found, skipping Oh My Zsh installation"
        return
    fi

    if ! command -v curl &>/dev/null; then
        warn "curl not found, skipping Oh My Zsh installation"
        return
    fi

    info "Installing Oh My Zsh..."
    local installer
    installer="$(curl -fsSL https://raw.githubusercontent.com/ohmyzsh/ohmyzsh/master/tools/install.sh)"
    KEEP_ZSHRC=yes sh -c "$installer" "" --unattended
}

# -------------------------------------------------------------------
# 3. Symlink config files
# -------------------------------------------------------------------
symlink_configs() {
    info "Creating symlinks..."
    local config_home="${XDG_CONFIG_HOME:-$HOME/.config}"

    # Zsh
    link_file "$DOTFILES_DIR/zsh/.zshrc"    "$HOME/.zshrc"
    link_file "$DOTFILES_DIR/zsh/.zprofile"  "$HOME/.zprofile"

    # Git
    # Preserve an existing identity before replacing the global config.
    touch "$LOCAL_GIT_CONFIG"
    chmod 600 "$LOCAL_GIT_CONFIG"
    if command -v git &>/dev/null; then
        if ! git config --file "$LOCAL_GIT_CONFIG" user.email >/dev/null 2>&1; then
            local git_email
            if git_email="$(git config --global --includes user.email 2>/dev/null)" && [ -n "$git_email" ]; then
                git config --file "$LOCAL_GIT_CONFIG" user.email "$git_email"
            else
                warn 'Set your email locally: git config --file ~/.gitconfig.local user.email "you@example.com"'
            fi
        fi
    fi
    link_file "$DOTFILES_DIR/git/.gitconfig"        "$HOME/.gitconfig"
    link_file "$DOTFILES_DIR/git/.gitignore_global"  "$HOME/.gitignore_global"

    # Ghostty (single config path to avoid duplicate loading across config/config.ghostty)
    link_file "$DOTFILES_DIR/ghostty/config" "$config_home/ghostty/config"

    # Lazygit
    if [ "$OS" = "Darwin" ]; then
        link_file "$DOTFILES_DIR/lazygit/config.yml" "$HOME/Library/Application Support/lazygit/config.yml"
    else
        link_file "$DOTFILES_DIR/lazygit/config.yml" "$config_home/lazygit/config.yml"
    fi

    # GitHub CLI
    link_file "$DOTFILES_DIR/gh/config.yml" "$config_home/gh/config.yml"

    # VSCode
    if [ "$OS" = "Darwin" ]; then
        local vscode_dir="$HOME/Library/Application Support/Code/User"
    else
        local vscode_dir="$config_home/Code/User"
    fi
    link_file "$DOTFILES_DIR/vscode/settings.json" "$vscode_dir/settings.json"

    # Cursor
    if [ "$OS" = "Darwin" ]; then
        local cursor_dir="$HOME/Library/Application Support/Cursor/User"
    else
        local cursor_dir="$config_home/Cursor/User"
    fi
    link_file "$DOTFILES_DIR/cursor/settings.json"    "$cursor_dir/settings.json"
    link_file "$DOTFILES_DIR/cursor/keybindings.json"  "$cursor_dir/keybindings.json"

    # Zed
    local zed_dir="$config_home/zed"
    link_file "$DOTFILES_DIR/zed/settings.json" "$zed_dir/settings.json"
    link_file "$DOTFILES_DIR/zed/keymap.json" "$zed_dir/keymap.json"
}

# -------------------------------------------------------------------
# 4. Platform- and tool-specific git setup
# -------------------------------------------------------------------
setup_git_config() {
    if ! command -v git &>/dev/null; then
        warn "git not found, skipping git local configuration"
        return
    fi

    if [ "$OS" = "Darwin" ]; then
        git config --file "$LOCAL_GIT_CONFIG" --replace-all credential.helper osxkeychain
    else
        # GitHub-specific gh helpers are configured below without requiring login.
        git config --file "$LOCAL_GIT_CONFIG" --replace-all credential.helper cache
    fi

    # Setup gh credential helpers for GitHub
    if command -v gh &>/dev/null; then
        local gh_path gh_helper
        gh_path="$(command -v gh)"
        printf -v gh_helper '!%q auth git-credential' "$gh_path"
        git config --file "$LOCAL_GIT_CONFIG" --replace-all "credential.https://github.com.helper" ""
        git config --file "$LOCAL_GIT_CONFIG" --add "credential.https://github.com.helper" "$gh_helper"
        git config --file "$LOCAL_GIT_CONFIG" --replace-all "credential.https://gist.github.com.helper" ""
        git config --file "$LOCAL_GIT_CONFIG" --add "credential.https://gist.github.com.helper" "$gh_helper"
    fi

    # Enable delta pager only when delta is installed so git doesn't break without it.
    if command -v delta &>/dev/null; then
        git config --file "$LOCAL_GIT_CONFIG" --replace-all core.pager delta
        git config --file "$LOCAL_GIT_CONFIG" --replace-all interactive.diffFilter "delta --color-only"
    else
        git config --file "$LOCAL_GIT_CONFIG" --unset-all core.pager >/dev/null 2>&1 || true
        git config --file "$LOCAL_GIT_CONFIG" --unset-all interactive.diffFilter >/dev/null 2>&1 || true
        warn "delta not found, using default git pager"
    fi

    # Keep machine settings local and avoid changing hooks in the current repo.
    if command -v git-lfs &>/dev/null; then
        git lfs install --file="$LOCAL_GIT_CONFIG" --skip-repo
    else
        warn "git-lfs not found, skipping Git LFS setup"
    fi
}

# -------------------------------------------------------------------
# Main
# -------------------------------------------------------------------
main() {
    echo ""
    echo "========================================="
    echo "  Dotfiles Setup - $([ "$OS" = "Darwin" ] && echo "macOS" || echo "Linux")"
    echo "========================================="
    echo ""

    install_packages
    install_oh_my_zsh
    symlink_configs
    setup_git_config

    echo ""
    info "Setup complete! Restart your terminal or run: source ~/.zshrc"
    echo ""
}

main "$@"

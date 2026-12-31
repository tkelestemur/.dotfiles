# Homebrew setup for non-login interactive shells (e.g., Linux desktop terminals)
if [ -z "${HOMEBREW_PREFIX:-}" ]; then
    if [ -x /opt/homebrew/bin/brew ]; then
        eval "$(/opt/homebrew/bin/brew shellenv)"
    elif [ -x /usr/local/bin/brew ]; then
        eval "$(/usr/local/bin/brew shellenv)"
    elif [ -x /home/linuxbrew/.linuxbrew/bin/brew ]; then
        eval "$(/home/linuxbrew/.linuxbrew/bin/brew shellenv)"
    fi
fi

# Path to your Oh My Zsh installation.
export ZSH="$HOME/.oh-my-zsh"

ZSH_THEME="robbyrussell"

plugins=(git)

if [ -f "$ZSH/oh-my-zsh.sh" ]; then
    source "$ZSH/oh-my-zsh.sh"

    # Keep robbyrussell's styling with a lowercase short hostname and home-relative path.
    PROMPT='%(?:%{$fg_bold[green]%}%1{➜%} :%{$fg_bold[red]%}%1{➜%} ) %{$fg[magenta]%}${(L)HOST%%.*}%{$reset_color%} %{$fg[cyan]%}%~%{$reset_color%}'
    PROMPT+=' $(git_prompt_info)'
fi

# Google Cloud SDK (Homebrew, manual install, or apt)
for _gcloud_dir in \
    "${HOMEBREW_PREFIX:+$HOMEBREW_PREFIX/share/google-cloud-sdk}" \
    "/opt/homebrew/share/google-cloud-sdk" \
    "/home/linuxbrew/.linuxbrew/share/google-cloud-sdk" \
    "$HOME/code/google-cloud-sdk" \
    "$HOME/google-cloud-sdk" \
    "/usr/share/google-cloud-sdk"; do
    if [ -n "$_gcloud_dir" ] && { [ -f "$_gcloud_dir/path.zsh.inc" ] || [ -f "$_gcloud_dir/completion.zsh.inc" ]; }; then
        [ -f "$_gcloud_dir/path.zsh.inc" ] && . "$_gcloud_dir/path.zsh.inc"
        [ -f "$_gcloud_dir/completion.zsh.inc" ] && . "$_gcloud_dir/completion.zsh.inc"
        break
    fi
done
unset _gcloud_dir
export CLOUDSDK_PYTHON_SITEPACKAGES=1

# NVM (Node Version Manager)
export NVM_DIR="$HOME/.nvm"
[ -s "$NVM_DIR/nvm.sh" ] && \. "$NVM_DIR/nvm.sh"
[ -s "$NVM_DIR/bash_completion" ] && \. "$NVM_DIR/bash_completion"

# Local binaries (uv, claude, etc.)
if [ -f "$HOME/.local/bin/env" ]; then
    . "$HOME/.local/bin/env"
elif [ -d "$HOME/.local/bin" ]; then
    case ":$PATH:" in
        *":$HOME/.local/bin:"*) ;;
        *) export PATH="$HOME/.local/bin:$PATH" ;;
    esac
fi

# Local API credentials (ignored by git)
_dotfiles_dir="${${(%):-%x}:A:h:h}"
if [ -f "$_dotfiles_dir/.env" ]; then
    set -a
    . "$_dotfiles_dir/.env"
    set +a
elif [ -f "$HOME/.dotfiles/.env" ]; then
    set -a
    . "$HOME/.dotfiles/.env"
    set +a
fi
unset _dotfiles_dir

alias lg="lazygit"
alias auth_gc="gcloud auth login --update-adc --force --no-launch-browser"

# Homebrew
export HOMEBREW_NO_ENV_HINTS=1

export XLA_FLAGS="--xla_backend_extra_options=xla_cpu_disable_new_fusion_emitters=true"
export XLA_PYTHON_CLIENT_PREALLOCATE="false"

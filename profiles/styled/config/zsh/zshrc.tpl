# Lazuli styled profile: ~/.zshrc (Oh My Zsh + zsh-autosuggestions + fastfetch/btop/btm)

export PATH="$HOME/.local/bin:/usr/local/bin:$PATH"
export ZSH="/usr/local/share/oh-my-zsh"
export ZSH_CUSTOM="/usr/local/share/oh-my-zsh/custom"
export ZSH_CACHE_DIR="${XDG_CACHE_HOME:-$HOME/.cache}/oh-my-zsh"
mkdir -p "$ZSH_CACHE_DIR/completions" 2>/dev/null || true

ZSH_THEME="robbyrussell"
DISABLE_AUTO_UPDATE="true"

plugins=(git sudo zsh-autosuggestions)

if [[ -f "$ZSH/oh-my-zsh.sh" ]]; then
    source "$ZSH/oh-my-zsh.sh"
fi

# Convenient CLI aliases
alias ll='ls -alF --color=auto'
alias la='ls -A --color=auto'
alias rdp-app='lazuli-app'
if command -v btm >/dev/null 2>&1; then
    alias top-btm='btm'
fi

# Show compact system snapshot on interactive terminal launch (once per shell)
if [[ -o interactive ]] && [[ -z "${LAZULI_FASTFETCH_SHOWN:-}" ]] && command -v fastfetch >/dev/null 2>&1; then
    export LAZULI_FASTFETCH_SHOWN=1
    if [[ -f /etc/lazuli/styled/fastfetch.jsonc ]]; then
        fastfetch --config /etc/lazuli/styled/fastfetch.jsonc
    else
        fastfetch
    fi
fi

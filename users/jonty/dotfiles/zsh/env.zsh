# Environment for every zsh, sourced from ~/.zshenv (written by home-manager).
typeset -U path # no duplicate PATH entries in nested shells

# Programs
export EDITOR="nvim"
export TERMINAL="kitty"
export PAGER="less"

# XDG Defaults
export XDG_CONFIG_HOME="$HOME/.config"
export XDG_DATA_HOME="$HOME/.local/share"
export XDG_CACHE_HOME="$HOME/.cache"
export XDG_STATE_HOME="$HOME/.local/state"

# Path
export PATH="$HOME/.local/bin:$PATH"

# Home Clean Up
export LESSHISTFILE="-"
export PYTHONSTARTUP="$XDG_CONFIG_HOME/python/startup.py"
export PYTHONPYCACHEPREFIX="$XDG_CACHE_HOME/cpython"
export NPM_CONFIG_USERCONFIG="$XDG_CONFIG_HOME/npm/npmrc"
export NODE_REPL_HISTORY="$XDG_DATA_HOME/node_repl_history"
export CARGO_HOME="$XDG_DATA_HOME/cargo"
export RUSTUP_HOME="$XDG_DATA_HOME/rustup"
export GOPATH="$XDG_DATA_HOME/go"
export GNUPGHOME="$XDG_DATA_HOME/gnupg"
export PASSWORD_STORE_DIR="$XDG_DATA_HOME/pass"
export SQLITE_HISTORY="$XDG_CACHE_HOME/sqlite_history"
export CLAUDE_CONFIG_DIR="$XDG_CONFIG_HOME/claude"

# Ledger
export LEDGER_FILE="$HOME/personal/finances/all.journal"

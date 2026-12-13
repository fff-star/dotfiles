#!/usr/bin/env bash
# First launch can fetch and run plugins. Use only a disposable test home.
set -euo pipefail
[[ $HOME == /home/desktop || $HOME == /tmp/* ]] || exit 2
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
export PATH="$HOME/.local/bin:$PATH"
export XDG_RUNTIME_DIR="$tmp" NVIM_LOG_FILE="$tmp/nvim.log"
export NVIM_TEST_SCRIPT="$(cd "$(dirname "$0")" && pwd)/check-nvim.lua"
export NVIM_TEST_RESULT="$tmp/nvim.ok"
export TERM=xterm-256color GIT_TERMINAL_PROMPT=0
cd "$HOME"

layout() {
    [[ -x .local/bin/fzf-preview.sh && ! -e post-install.sh && ! -e tests && ! -e .github ]]
    [[ -x .config/tmux/plugins/catppuccin/tmux/catppuccin.tmux ]]
    foot --check-config
    if command -v niri >/dev/null; then niri validate -c "$HOME/.config/niri/config.kdl"; fi
    echo 'PASS  chezmoi layout and terminal config'
}

shell() {
    timeout 240 zsh -ic '[[ -f ~/.zim/init.zsh && -n "$FZF_DEFAULT_COMMAND" ]]'
    while read -r directive module _; do
        [[ $directive == zmodule ]] || continue
        [[ -d .zim/modules/${module##*/} ]] || { echo "Missing Zim module $module"; exit 1; }
    done < .zimrc
    echo 'PASS  Zimfw and configured shell modules'
}

editor() {
    nvim --clean --headless '+if !has("nvim-0.12") | cquit | endif' +qa
    # Check the actual plugin directories even if Neovim exits 0 after a clone error.
    jq -r 'keys[]' .config/nvim/lazy-lock.json > "$tmp/plugins"
    if ! timeout 720 nvim --headless '+Lazy! install' '+lua dofile(vim.env.NVIM_TEST_SCRIPT)' '+qa' </dev/null ||
        [[ ! -s $NVIM_TEST_RESULT ]]; then
        # Headless Neovim can finish without a newline. Keep the summary marker separate.
        printf '\nFAIL  Neovim failed to load all dependencies\n'
        if [[ -f .local/state/nvim/mason.log ]]; then tail -40 .local/state/nvim/mason.log; fi
        exit 1
    fi
    [[ -s $tmp/plugins ]]
    while read -r plugin; do
        git -C ".local/share/nvim/lazy/$plugin" rev-parse --verify HEAD >/dev/null
    done < "$tmp/plugins"
    printf '\nPASS  lazy.nvim repositories, Tree-sitter parsers and Mason server binaries\n'
}

case ${1:-all} in
    layout|shell|editor) "$1" ;;
    all) layout; shell; editor ;;
    *) echo "Use layout, shell, editor or all." >&2; exit 2 ;;
esac

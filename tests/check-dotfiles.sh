#!/usr/bin/env bash
# First launch can fetch and run plugins. Use only a disposable test home.
set -euo pipefail
[[ $HOME == /home/desktop || $HOME == /tmp/* ]] || exit 2
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
export PATH="$HOME/.local/bin:$PATH"
export XDG_RUNTIME_DIR="$tmp" NVIM_LOG_FILE="$tmp/nvim.log"
NVIM_TEST_SCRIPT="$(cd "$(dirname "$0")" && pwd)/check-nvim.lua"
export NVIM_TEST_SCRIPT
export NVIM_TEST_RESULT="$tmp/nvim.ok"
export TERM=xterm-256color GIT_TERMINAL_PROMPT=0
cd "$HOME"

layout() {
    [[ -x .local/bin/fzf-preview.sh && ! -e post-install.sh && ! -e tests && ! -e .github ]]
    [[ -L .config/niri && $(readlink .config/niri) == niri-noctalia ]]
    [[ -x .local/bin/niri-display-menu && -x .local/bin/niri-record ]]
    [[ -s .config/nvim/lua/config/nearblack.lua && -s .config/ghostty/themes/NearBlack-OKLCH ]]
    [[ -s .local/share/fonts/BarPercentLeft/BarPercentLeft-Medium.otf ]]
    grep -Fxq "include=$HOME/.config/foot/nearblack-oklch.ini" .config/foot/foot.ini
    grep -Fq "$HOME/.local/bin/niri-record" .config/niri/config.kdl
    grep -Fq 'right -0.25' .config/niri/layout.kdl
    grep -Fq 'local/quiet-center' .local/state/noctalia/settings.toml
    grep -Fq 'NearBlack-Graphite' .local/state/noctalia/settings.toml
    for plugin in quick-power quiet-center recording; do
        [[ -s .local/share/noctalia/plugins/$plugin/plugin.toml ]]
    done
    zsh -n .zshrc
    zsh -n .p10k.zsh
    bash -n .local/share/noctalia/plugins/quiet-center/preview.sh
    /usr/bin/python3 - <<'PY'
import ast, json, pathlib, tomllib, pyudev
for file in ('.local/bin/niri-display-menu', '.local/bin/niri-record', '.config/qutebrowser/config.py'):
    ast.parse(pathlib.Path(file).read_text(), filename=file)
for root in ('.config/noctalia', '.config/luciole', '.config/yazi', '.local/share/noctalia/plugins'):
    for file in pathlib.Path(root).rglob('*.toml'):
        tomllib.loads(file.read_text())
for file in pathlib.Path('.config/noctalia/palettes').glob('*.json'):
    json.loads(file.read_text())
PY
    foot --check-config
    if command -v niri >/dev/null; then
        niri validate -c "$HOME/.config/niri/config.kdl"
        [[ -f .config/systemd/user/niri.service.wants/niri-display-menu.service ]]
    fi
    if command -v noctalia >/dev/null; then
        [[ -f .config/systemd/user/niri.service.wants/niri-noctalia.service ]]
        noctalia config validate
        noctalia plugins lint .local/share/noctalia/plugins/{quick-power,quiet-center,recording}
    fi
    if command -v ghostty >/dev/null; then ghostty +validate-config; fi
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
        printf '\nFAIL  Neovim plugin or Tree-sitter parser check failed\n'
        exit 1
    fi
    [[ -s $tmp/plugins ]]
    while read -r plugin; do
        git -C ".local/share/nvim/lazy/$plugin" rev-parse --verify HEAD >/dev/null
    done < "$tmp/plugins"
    printf '\nPASS  lazy.nvim repositories and Tree-sitter parsers\n'
}

case ${1:-all} in
    layout|shell|editor) "$1" ;;
    all) layout; shell; editor ;;
    *) echo "Use layout, shell, editor or all." >&2; exit 2 ;;
esac

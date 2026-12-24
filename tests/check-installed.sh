#!/usr/bin/env bash
# Run as the user whose packages and generated files are being checked.
set -euo pipefail
cd "$(dirname "$0")/.."
repo=$PWD
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
cd "$tmp"
export PATH="$HOME/.local/bin:$PATH"
export LANG=C.UTF-8 XDG_RUNTIME_DIR="$tmp" NVIM_LOG_FILE="$tmp/nvim.log"
config=${XDG_CONFIG_HOME:-$HOME/.config}
data=${XDG_DATA_HOME:-$HOME/.local/share}

require() {
    local tool
    for tool; do
        command -v "$tool" >/dev/null || { echo "Missing command: $tool" >&2; return 1; }
    done
}

core() {
    require zsh tmux fzf rg zoxide jq chafa git nvim tree-sitter gcc g++ clang clang++ \
        pkg-config gdb cmake ninja make node npm python3
    command -v fd >/dev/null || require fdfind
    command -v bat >/dev/null || require batcat
    require btop
    printf 'first\nsecond\n' | fzf --filter=second | grep -Fx second
    nvim --clean --headless '+if !has("nvim-0.12") | cquit | endif' +qa
    tree-sitter --version
    echo 'module.exports = grammar({name:"smoke",rules:{source_file:$=>repeat($.word),word:$=>/[a-z]+/}});' > grammar.js
    tree-sitter generate
    tree-sitter build -o parser.so
    cat > verify.lua <<'EOF'
assert(vim.treesitter.language.add("smoke", {path = vim.fn.getcwd() .. "/parser.so"}))
local root = vim.treesitter.get_string_parser("hello world", "smoke"):parse()[1]:root()
assert(not root:has_error() and root:named_child_count() == 2)
EOF
    nvim --clean -l verify.lua
    python3 -c 'import pynvim'
    node -e 'if (6 * 7 !== 42) process.exit(1)'
    npm --version
    printf 'cmake_minimum_required(VERSION 3.16)\nproject(smoke LANGUAGES CXX)\nadd_executable(example example.cpp)\n' > CMakeLists.txt
    echo 'int main() { return 0; }' > example.cpp
    cmake -S . -B build -G Ninja
    cmake --build build
    ./build/example
}

languages() {
    require cargo rustc go
    mkdir -p rust/src
    printf '[package]\nname = "smoke"\nversion = "0.1.0"\nedition = "2021"\n' > rust/Cargo.toml
    echo 'fn main() { println!("rust-ok"); }' > rust/src/main.rs
    [[ $(cargo run --offline --quiet --manifest-path rust/Cargo.toml) == rust-ok ]]
    printf 'package main\nimport "fmt"\nfunc main(){fmt.Print("go-ok")}\n' > main.go
    GOTOOLCHAIN=local GOPROXY=off GOCACHE="$tmp/go-cache" go build -o go-example main.go
    [[ $(./go-example) == go-ok ]]
}

wayland() {
    require foot footclient fuzzel wl-copy wl-paste grim slurp brightnessctl wpctl \
        notify-send gdbus gtk-launch ffmpeg ffprobe jq
    /usr/bin/python3 -c 'import pyudev'
    foot --version
    fuzzel --version
    wl-copy --version
    if command -v niri >/dev/null; then niri --version; fi
}

fonts() {
    local font
    font=$(fc-match -f '%{file}' '0xProto Nerd Font')
    [[ $font == "$data"/fonts/0xProto/*.ttf && -s $font ]]
    fc-scan -f '%{family}\n' "$font" | grep -F '0xProto Nerd Font'
    fc-list :lang=zh-cn family | grep -i 'Noto Sans CJK' >/dev/null
    fc-list : family | grep -F 'Noto Color Emoji' >/dev/null
}

input_method() {
    require fcitx5 fcitx5-configtool
    grep -Fx 'GTK_IM_MODULE=wayland' "$config/environment.d/fcitx5.conf"
    grep -Fx 'DefaultIM=rime' "$config/fcitx5/profile"
    grep -Fx '0=Shift_L' "$config/fcitx5/config"
    grep -F 'accept: Control+g, send: Escape' "$data/fcitx5/rime/default.custom.yaml"
    grep -F 'switches/@0/reset' "$data/fcitx5/rime/rime_ice.custom.yaml"
    if command -v im-config >/dev/null; then
        grep -Fx 'run_im fcitx5' "$HOME/.xinputrc"
    else
        grep -Fx 'Exec=fcitx5' "$config/autostart/org.fcitx.Fcitx5.desktop"
    fi
}

documents() {
    require latexmk xelatex zathura
    local -a display=()
    if [[ -z ${DISPLAY:-} ]] && command -v xvfb-run >/dev/null; then
        display=(xvfb-run -a)
    fi
    "${display[@]}" zathura --version 2>&1 | tee zathura.log
    grep -qi 'pdf-poppler' zathura.log || { echo 'FAIL  Zathura did not load pdf-poppler'; return 1; }
    cat > sample.tex <<'EOF'
\documentclass[fontset=fandol]{ctexart}
\begin{document}
中文排版测试，数学公式 $1+2=3$。
\end{document}
EOF
    if ! latexmk -xelatex -halt-on-error -interaction=nonstopmode sample.tex > latexmk.log 2>&1; then
        tail -80 latexmk.log
        return 1
    fi
    [[ $(head -c 5 sample.pdf) == %PDF- ]]
    if grep -F 'Missing character:' sample.log; then return 1; fi
}

music() {
    require mpc ncmpcpp
    [[ -d $HOME/Music && -d $config/mpd/playlists && -d $data/lyrics ]]
    mpc help >/dev/null
    ncmpcpp --version
    if ! command -v mpd >/dev/null; then
        echo 'SKIP  MPD daemon unavailable, music clients checked'
        return
    fi
    # Keep the repository settings but isolate the socket, FIFO and library.
    mkdir -p "$tmp/player/.config/mpd/playlists" "$tmp/player/Music"
    sed -e "s|^bind_to_address .*|bind_to_address \"$tmp/mpd.sock\"|" \
        -e "s|/tmp/mpd.fifo|$tmp/mpd.fifo|" "$repo/dot_config/mpd/mpd.conf" > "$tmp/test.conf"
    HOME="$tmp/player" mpd --no-daemon --stderr "$tmp/test.conf" >mpd.log 2>&1 &
    player=$!
    trap 'kill "$player" 2>/dev/null || true; wait "$player" || true' EXIT
    for ((i=0; i<50; i++)); do
        if [[ -S $tmp/mpd.sock ]] && mpc -h "$tmp/mpd.sock" status; then return 0; fi
        kill -0 "$player" 2>/dev/null || break
        sleep 0.1
    done
    cat mpd.log >&2
    return 1
}

browser() {
    require qutebrowser python3
    QT_QPA_PLATFORM=offscreen qutebrowser --help | grep -F -- '--config-py' >/dev/null
    python3 -c 'import ast, pathlib, sys; ast.parse(pathlib.Path(sys.argv[1]).read_text())' \
        "$repo/dot_config/private_qutebrowser/config.py.tmpl"
}

case ${1:-} in
    default) checks=(core) ;;
    desktop) checks=(wayland fonts input_method) ;;
    languages) checks=(languages) ;;
    documents) checks=(documents) ;;
    media) checks=(music browser) ;;
    all) checks=(core languages wayland fonts input_method documents music browser) ;;
    *) echo "Use default, desktop, languages, documents, media or all." >&2; exit 2 ;;
esac
failed=0
for check in "${checks[@]}"; do
    echo "Checking $check"
    # Run every check even if a different group failed. Keep errexit in the child.
    set +e
    ( set -e; "$check" )
    status=$?
    set -e
    if (( status )); then echo "FAIL  $check"; failed=1; else echo "PASS  $check"; fi
done
exit "$failed"

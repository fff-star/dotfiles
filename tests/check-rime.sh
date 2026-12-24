#!/usr/bin/env bash
# Launch only the keyboard and Rime addons against a disposable HOME.
set -euo pipefail
root=$(mktemp -d)
pid=''
cleanup() {
    if [[ -n $pid ]]; then
        kill "$pid" 2>/dev/null || true
        wait "$pid" || true
    fi
    rm -rf -- "$root"
}
trap cleanup EXIT
: "${1:?Pass a freshly configured test HOME}"
mkdir -p "$root/.config/fcitx5" "$root/.local/share/fcitx5"
cp "$1/.config/fcitx5/profile" "$root/.config/fcitx5/"
cp "$1/.config/fcitx5/config" "$root/.config/fcitx5/"
cp -R "$1/.local/share/fcitx5/rime" "$root/.local/share/fcitx5/"
build="$root/.local/share/fcitx5/rime/build"
[[ ! -e $build ]] || { echo "Use a clean fixture without precompiled dictionaries."; exit 1; }
# Fcitx 5.1.12 in Debian 13 lists -k in help but only parses --keep.
env -i HOME="$root" PATH=/usr/bin:/bin LANG=C.UTF-8 XDG_RUNTIME_DIR="$root" \
    fcitx5 --keep --disable=all --enable=keyboard,rime >"$root/log" 2>&1 &
pid=$!
# Debian can use precompiled distro tables directly from the shared directory.
has_table() { [[ -s $build/$1 || -s /usr/share/rime-data/build/$1 ]]; }
for ((i=0; i<240; i++)); do
    if [[ -s $build/rime_ice.table.bin && -s $build/rime_ice.prism.bin &&
          -s $build/radical_pinyin.table.bin && -s $build/melt_eng.table.bin ]] &&
          has_table double_pinyin_mspy.prism.bin && has_table pinyin_simp.table.bin &&
          has_table luna_pinyin.table.bin; then
        for schema in rime_ice pinyin_simp luna_pinyin double_pinyin_mspy; do
            grep -q "schema: $schema" "$build/default.yaml"
        done
        grep -q 'F4' "$build/default.yaml"
        grep -q 'Control+g' "$build/default.yaml"
        grep -q 'Shift_L: noop' "$build/default.yaml"
        echo 'PASS  Fcitx5 loaded Rime, deployed Ice and found all four schemas'
        exit 0
    fi
    if ! kill -0 "$pid" 2>/dev/null; then
        echo 'FAIL  Fcitx5 exited before Rime deployment finished' >&2
        break
    fi
    sleep 1
done
cat "$root/log" >&2
if [[ -d $build ]]; then ls -lh "$build" >&2; fi
exit 1

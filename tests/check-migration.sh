#!/usr/bin/env bash
# Real chezmoi conversion, confined to a disposable HOME. No package transaction.
set -euo pipefail
cd "$(dirname "$0")/.."
source ./post-install.sh
root=$(mktemp -d)
trap 'rm -rf -- "$root"' EXIT
export HOME="$root/desktop"
export XDG_CONFIG_HOME="$HOME/.config" XDG_STATE_HOME="$HOME/.local/state" XDG_DATA_HOME="$HOME/.local/share"
export XDG_CACHE_HOME="$HOME/.cache" XDG_RUNTIME_DIR="$root/run"
unset DISPLAY WAYLAND_DISPLAY DBUS_SESSION_BUS_ADDRESS NIRI_SOCKET NIRI_CONFIG
mkdir -m 700 "$HOME" "$XDG_RUNTIME_DIR"
mkdir -p "$root/old/dot_config/niri/dms"
echo legacy > "$root/old/dot_config/niri/config.kdl"
echo custom > "$root/old/dot_config/niri/dms/binds.kdl"
chezmoi --source "$root/old" apply --no-tty
echo unmanaged > "$HOME/.config/niri/untracked.kdl"
mkdir -p "$XDG_DATA_HOME" "$XDG_STATE_HOME/noctalia"
(umask 077; mkdir -p "$XDG_DATA_HOME/fcitx5/rime")
echo 'patch: {}' > "$XDG_DATA_HOME/fcitx5/rime/default.custom.yaml"
echo '# Keep the existing GUI state' > "$XDG_STATE_HOME/noctalia/settings.toml"
echo '# Existing file handlers' > "$XDG_CONFIG_HOME/mimeapps.list"
echo '# Bash disabled' > "$HOME/.bashrc.bak"
groups=1
apply_checkout </dev/null
core_chezmoi verify
[[ -s $HOME/.zshrc && ! -e $HOME/.bashrc && ! -L $HOME/.config/niri ]]
grep -Fxq legacy "$HOME/.config/niri/config.kdl"
[[ ! -e $HOME/.config/niri-noctalia && ! -e $HOME/.config/fcitx5 ]]
echo 'PASS  core tools preserved the old desktop and the Bash opt-out'
groups='4 5 6'
for pass in 1 2; do
    echo "Migration pass $pass"
    apply_checkout </dev/null
    chezmoi --source "$repo" verify
    [[ $(readlink "$HOME/.config/niri") == niri-noctalia ]]
    grep -Fq 'include "layout.kdl"' "$HOME/.config/niri/config.kdl"
    grep -Fxq 'patch: {}' "$XDG_DATA_HOME/fcitx5/rime/default.custom.yaml"
    grep -Fxq '# Keep the existing GUI state' "$XDG_STATE_HOME/noctalia/settings.toml"
    grep -Fxq '# Existing file handlers' "$XDG_CONFIG_HOME/mimeapps.list"
    if grep -q '127.0.0.1:7897' "$HOME/.config/niri/config.kdl"; then die "Unexpected proxy"; fi
done
copies=("$HOME"/.config/niri-backup.*/niri)
[[ ${#copies[@]} == 1 ]]
grep -Fxq legacy "${copies[0]}/config.kdl"
grep -Fxq custom "${copies[0]}/dms/binds.kdl"
grep -Fxq unmanaged "${copies[0]}/untracked.kdl"
tool=$(command -v chezmoi)
PATH="$root/empty" "$tool" --source "$repo" cat "$HOME/.config/niri-noctalia/config.kdl" > "$root/no-shell.kdl"
grep -Fq 'spawn "fuzzel"' "$root/no-shell.kdl"
echo "PASS  actual chezmoi migration preserved existing settings, backup and unmanaged files"

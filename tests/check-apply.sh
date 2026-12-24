#!/usr/bin/env bash
# Apply only to the disposable home used for package checks.
set -euo pipefail
[[ $HOME == /home/desktop || $HOME == /tmp/* ]] || exit 2
cd "$(dirname "$0")/.."
source ./post-install.sh
case ${1:-} in
    default) groups=1 ;;
    desktop) groups='4 5 6' ;;
    all) groups='1 2 3 4 5 6 7 8 9' ;;
    *) die 'Use default, desktop or all.' ;;
esac
for pass in 1 2; do
    echo "Applying $1 dotfiles, pass $pass"
    apply_checkout </dev/null
    if [[ $1 == default ]]; then
        core_chezmoi verify
        [[ -s $HOME/.bashrc && -s $HOME/.zshrc && -s $HOME/.config/nvim/init.lua ]]
        [[ -x $HOME/.local/bin/fzf-preview.sh ]]
        for path in .config/{niri,niri-noctalia,foot,fcitx5,noctalia} .local/share/{fonts,fcitx5,noctalia}; do
            [[ ! -e $HOME/$path && ! -L $HOME/$path ]] || die "Unexpected desktop path $path"
        done
    else
        chezmoi --source "$repo" verify
    fi
done
echo "PASS  $1 chezmoi targets verified after both applications"

#!/usr/bin/env bash
# Real package transactions. Only for disposable CI containers.
set -euo pipefail
cd "$(dirname "$0")/.."
[[ $HOME == /home/desktop && $(id -un) == desktop && -d /tmp/empty-skel ]] || {
    echo 'Run inside the Post-install workflow container.' >&2
    exit 1
}
source ./post-install.sh
source /etc/os-release
select_platform
token=${POST_INSTALL_GITHUB_TOKEN:-}
unset POST_INSTALL_GITHUB_TOKEN

# Set the expected groups independently of the actual menu responses.
case ${1:-} in
    default) groups=1; selection='' ;;
    desktop) groups='4 5 6'; selection=$groups ;;
    languages) groups='2 3'; selection=$groups ;;
    documents) groups=7; selection=$groups ;;
    media) groups='8 9'; selection=$groups ;;
    all) groups='1 2 3 4 5 6 7 8 9'; selection=all ;;
    *) die 'Unknown test suite' ;;
esac
login=no nerd=yes ice=yes
plan
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
{
    printf '%s\nn\n' "$selection" # Apply the checkout in a separate test.
    if selected 1; then echo n; fi
    if selected 5; then echo y; fi
    if selected 6; then printf 'y\ny\n'; fi
    echo y
} > "$tmp/answers"

# Include pre-existing files so a second run cannot silently lose the first backup.
if selected 6; then
    # Match chezmoi's private directories so apply never needs a TTY to change modes.
    mkdir -p "$HOME/.config" "$HOME/.local/share"
    (umask 077; mkdir -p "$HOME/.config/fcitx5" "$HOME/.local/share/fcitx5/rime")
    echo '# original profile' > "$HOME/.config/fcitx5/profile"
    echo '# personal phrases' > "$HOME/.local/share/fcitx5/rime/custom_phrase.txt"
fi

# Compare the installed packages and the paths managed by the menu, excluding
# cache files and logs. File identities catch even rewrites with identical bytes.
snapshot() (
    cd "$HOME"
    export LC_ALL=C
    if [[ $manager == apt-get ]]; then
        dpkg-query -W -f='${binary:Package} ${Version} ${db:Status-Status}\n' | sort
    else
        rpm -qa --qf '%{NAME}.%{ARCH} %{EPOCHNUM}:%{VERSION}-%{RELEASE}\n' | sort
    fi
    local path
    for path in .xinputrc .config/{fcitx5,environment.d,autostart,mpd} Music \
                .local/{bin,opt/post-install,state/post-install,share/{fcitx5,fonts,lyrics}}; do
        if [[ -e $path || -L $path ]]; then
            find "$path" -printf '%p %y %m %i %l\n' | sort
            find "$path" -type f -print0 | sort -z | xargs -0 -r sha256sum
        fi
    done
)

for pass in 1 2; do
    echo "Installation pass $pass for groups $groups"
    POST_INSTALL_GITHUB_TOKEN="$token" ./post-install.sh < "$tmp/answers"
    if selected 6; then
        originals=("$HOME"/.local/state/post-install/backup.*/config/fcitx5/profile)
        [[ ${#originals[@]} == 1 ]] && grep -Fxq '# original profile' "${originals[0]}" ||
            die "Original Fcitx5 profile missing or backed up twice"
        grep -Fxq '# personal phrases' "$HOME/.local/share/fcitx5/rime/custom_phrase.txt" ||
            die "Personal Rime phrases were overwritten"
    fi
    snapshot > "$tmp/pass-$pass"
done
unset token
diff -u "$tmp/pass-1" "$tmp/pass-2" || die "Repeated installation changed packages or managed files"
echo "PASS  groups $groups unchanged after a second installation"

installed() {
    if [[ $manager == apt-get ]]; then
        [[ $(dpkg-query -W -f='${db:Status-Status}' "$1" 2>/dev/null) == installed ]]
    else
        rpm -q --whatprovides "$1" >/dev/null
    fi
}
missing=0
for pkg in "${packages[@]}"; do
    if ! installed "$pkg"; then echo "FAIL  missing required package $pkg"; missing=1; fi
done
for pkg in "${optional[@]}"; do
    if installed "$pkg"; then
        echo "PASS  optional package $pkg installed"
    elif [[ $manager == apt-get ]]; then
        if apt-cache show "$pkg" 2>/dev/null | grep -Fx "Package: $pkg" >/dev/null; then
            echo "FAIL  available package $pkg was skipped"; missing=1
        else
            echo "SKIP  $pkg unavailable in enabled repositories"
        fi
    else
        candidates=$(dnf -q repoquery --queryformat '%{name}\n' "$pkg")
        if grep -Fxq "$pkg" <<< "$candidates"; then
            echo "FAIL  available package $pkg was skipped"; missing=1
        else
            echo "SKIP  $pkg unavailable in enabled repositories"
        fi
    fi
done
(( missing == 0 )) || exit 1
echo "PASS  groups $groups installed all ${#packages[@]} required packages"

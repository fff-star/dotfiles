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
    default) groups='1 4 5 6'; selection='' ;;
    languages) groups='2 3'; selection=$groups ;;
    documents) groups=7; selection=$groups ;;
    media) groups='8 9'; selection=$groups ;;
    all) groups='1 2 3 4 5 6 7 8 9'; selection=all ;;
    *) die 'Unknown test suite' ;;
esac
login=no nerd=yes ice=yes
plan
{
    printf '%s\nn\n' "$selection" # Apply the checkout in a separate test.
    if selected 1; then echo n; fi
    if selected 5; then echo y; fi
    if selected 6; then printf 'y\ny\n'; fi
    echo y
} | POST_INSTALL_GITHUB_TOKEN="$token" ./post-install.sh
unset token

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

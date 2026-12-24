#!/usr/bin/env bash
# Offline regression tests. No root privileges, network or system changes.
set -euo pipefail
cd "$(dirname "$0")/.."
source ./post-install.sh
root=$(mktemp -d)
trap 'rm -rf -- "$root"' EXIT
export HOME="$root/test home" SHELL=/bin/bash XDG_SESSION_TYPE=wayland
export XDG_CONFIG_HOME="$HOME/custom config" XDG_DATA_HOME="$HOME/data" XDG_STATE_HOME="$HOME/state"
config=$XDG_CONFIG_HOME data=$XDG_DATA_HOME state=$XDG_STATE_HOME
rime="$data/fcitx5/rime"
mkdir -p "$HOME"
export TMPDIR="$root"
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1
# Only local fixture clones are possible, even if the upstream URL changes.
export GIT_ALLOW_PROTOCOL=file
export GIT_CONFIG_COUNT=1 GIT_CONFIG_KEY_0="url.file://$root/ice.insteadOf"
export GIT_CONFIG_VALUE_0=https://github.com/iDvel/rime-ice.git

check() { grep -Fq -- "$2" "$1" || die "Missing '$2' in $1"; }
fresh() { work=$(mktemp -d); backup=''; }
sudo() { echo "$*" >> "$TMPDIR/packages"; }
im-config() {
    [[ $1 == -n && $2 == fcitx5 && $HOME == "$work/im-config" ]] || die 'Wrong im-config call'
    if [[ -n ${im_error:-} ]]; then echo "$im_error" >&2; return 1; fi
    echo 'run_im fcitx5' > "$HOME/.xinputrc"
}
export -f sudo
bash -n post-install.sh
./post-install.sh --dry-run > "$root/default" <<< $'\n\n'
check "$root/default" 'Select [1]'
grep -Fxq 'Selected: 1' "$root/default"
if grep -Eq '0xProto Nerd Font from GitHub|Download Rime Ice|Use Wayland settings' "$root/default"; then
    die "Default installation prompted for desktop options"
fi
./post-install.sh --dry-run > "$root/preview" <<<'10
6,6



'
check "$root/preview" "Choose numbers"
check "$root/preview" "Selected: 6"
check "$root/preview" "Preview only"
./post-install.sh > "$root/quit" <<<'q'
if (( EUID != 0 )); then
    ./post-install.sh > "$root/cancel" <<<'1
n
n
n'
    check "$root/cancel" "Cancelled"
fi
[[ ! -e $root/packages && -z $(ls -A "$HOME") ]]
if ./post-install.sh --dry-run </dev/null 2>/dev/null >/dev/null; then die "Unexpected success on EOF"; fi
echo 'PASS  preview, invalid input, quit, cancellation and EOF'

if (( EUID != 0 )); then
    (
        sudo() { return 73; }
        export -f sudo
        rc=0
        printf '6\nn\nn\ny\ny\n' | ./post-install.sh > "$root/failed-install" || rc=$?
        [[ $rc == 73 && -z $(ls -A "$HOME") ]]
    )
    echo 'PASS  package-manager failure stops before user configuration'
fi

PRETTY_NAME=Test
platforms=(debian:13 fedora:44 fedora:45 ubuntu:24.04 ubuntu:26.04)
use_platform() {
    ID=${1%:*}
    VERSION_ID=${1#*:}
    select_platform
    if [[ $ID == fedora ]]; then [[ $manager == dnf ]]; else [[ $manager == apt-get ]]; fi
}
for unsupported in ubuntu:22.04 ubuntu:25.10 ubuntu: ubuntu:26.10 linuxmint:22; do
    if (use_platform "$unsupported") 2>/dev/null; then die "Accepted $unsupported"; fi
done
for platform in "${platforms[@]}"; do
    use_platform "$platform"
    menu >/dev/null <<<'all

y
y
y
y'
    plan
    [[ $groups == '1 2 3 4 5 6 7 8 9' && $apply_dotfiles == no && $login == yes && $ice == yes && $nerd == yes ]]
    [[ " ${packages[*]} " == *' fcitx5-rime '* ]]
    for pkg in python3-pyudev jq btop; do
        [[ " ${packages[*]} " == *" $pkg "* ]] || die "Missing $pkg on $platform"
    done
    for pkg in niri noctalia luciole wl-mirror wf-recorder yazi lazygit; do
        [[ " ${optional[*]} " == *" $pkg "* ]] || die "Missing optional $pkg on $platform"
    done
    [[ " ${optional[*]} " != *' dms-cli '* ]]
    for pkg in clangd clang-tools-extra rust-analyzer gopls; do
        [[ " ${packages[*]} " != *" $pkg "* ]] || die "Unexpected language server package $pkg on $platform"
    done
    if [[ $manager == apt-get ]]; then
        [[ " ${packages[*]} " == *' librime-plugin-lua '* && " ${packages[*]} " != *' brise '* ]]
    else
        [[ " ${packages[*]} " == *' librime-lua '* && " ${packages[*]} " == *' brise '* ]]
    fi
    menu >/dev/null <<<'1
y
n'
    plan
    [[ $apply_dotfiles == yes && ${packages[*]} == *zsh* ]]
    if [[ $manager == apt-get ]]; then
        [[ " ${packages[*]} " != *' neovim '* && -n $nvim_arch && -n $ts_arch ]]
    else
        [[ " ${packages[*]} " == *' neovim '* && ${packages[*]} == *tree-sitter-cli* ]]
    fi
    for pkg in gcc clang cmake ninja-build gdb; do
        [[ " ${packages[*]} " == *" $pkg "* ]] || die "Missing $pkg in group 1 on $ID"
    done
    if [[ $manager == apt-get ]]; then
        [[ ${packages[*]} == *build-essential* && ${packages[*]} == *pkg-config* ]]
    else
        [[ ${packages[*]} == *gcc-c++* && ${packages[*]} == *pkgconf-pkg-config* ]]
    fi
    [[ ${packages[*]} != *fcitx* && ${packages[*]} != *cargo* && ${packages[*]} != *golang* ]]
    core_packages="${packages[*]}" core_optional="${optional[*]}"
    menu >/dev/null <<< $'\n\n'
    plan
    [[ $groups == 1 && $apply_dotfiles == no && $nerd == no && $ice == no ]]
    [[ ${packages[*]} == "$core_packages" && ${optional[*]} == "$core_optional" ]]
    for pkg in foot fuzzel wl-clipboard niri noctalia fontconfig fcitx5; do
        [[ " $core_packages $core_optional " != *" $pkg "* ]] || die "Unexpected default package $pkg on $platform"
    done
    menu >/dev/null <<< $'1 4 5 6\n\n\n\n\n'
    plan
    [[ $groups == '1 4 5 6' && $nerd == yes && $ice == yes ]]
    [[ " ${packages[*]} " == *' foot '* && " ${packages[*]} " == *' fcitx5 '* ]]
    menu >/dev/null <<<'2
n'
    plan
    [[ $apply_dotfiles == no && ${packages[*]} == *rust* && ${packages[*]} == *cargo* ]]
    [[ ${packages[*]} != *golang* && ${packages[*]} != *neovim* && ${packages[*]} != *clang* ]]
    menu >/dev/null <<<'3
n'
    plan
    [[ ${packages[*]} == *golang* && ${packages[*]} != *cargo* && ${packages[*]} != *rust* ]]
    groups='2 3 4 5 6 7 8 9'
    plan
    [[ ${packages[*]} != *clang* && ${packages[*]} != *cmake* && ${packages[*]} != *gcc* ]]
done
echo 'PASS  Debian, Fedora and Ubuntu 24.04/26.04 package selection and release checks'
if (( EUID != 0 )); then
    chezmoi() { echo "$*" >> "$TMPDIR/chezmoi.log"; }
    export -f chezmoi
    printf '2\nn\ny\n' | ./post-install.sh > "$root/skip"
    [[ ! -e $root/chezmoi.log ]]
    printf '3\ny\ny\n' | ./post-install.sh > "$root/apply"
    check "$root/chezmoi.log" "--source $PWD apply --less-interactive"
    [[ $(wc -l < "$root/chezmoi.log") == 1 ]]
    unset -f chezmoi
    echo 'PASS  independent chezmoi skip and apply'
fi

(
    HOME="$root/migration"
    old="$HOME/.config/niri"
    new="$HOME/.config/niri-noctalia"
    mkdir -p "$old/dms" "$new"
    echo original > "$old/config.kdl"
    echo custom > "$old/dms/local.kdl"
    echo current > "$new/config.kdl"
    if (( EUID != 0 )); then
        chezmoi() { return 64; }
        export -f chezmoi
        printf '3\ny\nn\n' | ./post-install.sh > "$root/decline"
        check "$root/decline" "Cancelled"
        [[ ! -L $old && -f $old/dms/local.kdl ]]
    fi
    chezmoi() { [[ -L $old ]] || die "Migration did not prepare the symlink"; return 27; }
    rc=0
    apply_checkout || rc=$?
    [[ $rc == 27 && ! -L $old ]]
    check "$old/dms/local.kdl" custom
    chezmoi() { [[ -L $old ]] || ln -s niri-noctalia "$old"; }
    apply_checkout
    apply_checkout
    [[ -L $old && $(readlink "$old") == niri-noctalia ]]
    check "$old/config.kdl" current
    copies=("$HOME"/.config/niri-backup.*/niri/dms/local.kdl)
    [[ ${#copies[@]} == 1 ]]
    check "${copies[0]}" custom
)
echo 'PASS  niri migration, cancellation, rollback and idempotent reapply'

mkdir -p "$rime/pinyin_simp.userdb" "$config/fcitx5" "$rime/sync"
echo learned > "$rime/pinyin_simp.userdb/data"
echo device > "$rime/sync/id"
echo original > "$rime/default.custom.yaml"
echo personal > "$rime/custom_phrase.txt"
echo profile > "$config/fcitx5/profile"
echo hotkeys > "$config/fcitx5/config"
echo 'run_im ibus' > "$HOME/.xinputrc"
fresh
use_platform debian:13
apt-get() { die "Unprivileged apt-get"; }
menu >/dev/null <<<'6
n
n
n'
plan
install_packages
check "$root/packages" 'apt-get update'
check "$root/packages" 'apt-get install -y --no-remove'
[[ ${packages[*]} != *librime-plugin-lua* ]]
configure_input
check "$backup/home/.xinputrc" 'run_im ibus'
check "$backup/config/fcitx5/profile" profile
check "$backup/config/fcitx5/config" hotkeys
check "$config/fcitx5/config" '0=Shift_L'
check "$rime/default.custom.yaml" 'accept: Control+g, send: Escape'
[[ ! -e $rime/rime_ice.custom.yaml ]]
check "$backup/data/fcitx5/rime/default.custom.yaml" original
check "$config/environment.d/fcitx5.conf" GTK_IM_MODULE=fcitx
check "$HOME/.xinputrc" 'run_im fcitx5'
check "$config/fcitx5/profile" DefaultIM=rime
check "$rime/default.custom.yaml" double_pinyin_mspy
if grep -q rime_ice "$rime/default.custom.yaml"; then die "Unexpected Ice schema"; fi
echo 'PASS  simulated Debian X11, IBus switch, stock schemas and backup'

use_platform fedora:44
dnf() { die "Unexpected repoquery"; }
session=wayland ice=yes
plan
install_packages
check "$root/packages" 'dnf install -y'
fresh
if ( set -e; configure_input ) 2>/dev/null; then die 'Unexpected successful clone'; fi
check "$config/environment.d/fcitx5.conf" GTK_IM_MODULE=fcitx
[[ ! -e $config/autostart && ! -e $rime/rime_ice.dict.yaml ]]
echo 'PASS  failed Rime Ice download leaves settings unchanged'

mkdir -p "$root/ice"/{cn_dicts,en_dicts,lua,opencc}
for name in cn_dicts/base.dict.yaml en_dicts/sample lua/sample opencc/sample {rime_ice,melt_eng,radical_pinyin}.{dict,schema}.yaml symbols{,_caps}_v.yaml default.custom.yaml custom_phrase.txt; do
    echo sample > "$root/ice/$name"
done
git init -q "$root/ice"
git -C "$root/ice" add .
git -C "$root/ice" -c user.name=Tester -c user.email=test@example.invalid commit -qm fixture
for mask in 0002 0022 0077; do
    (
        umask "$mask"
        fresh
        config="$root/mode-$mask/config" data="$root/mode-$mask/data"
        configure_input
        : > "$work/reference"
        expected=$(stat -c %a "$work/reference")
        for preset in default rime_ice; do
            [[ $(stat -c %a "$data/fcitx5/rime/$preset.custom.yaml") == "$expected" ]]
        done
        for dir in "$config/fcitx5" "$data/fcitx5" "$data/fcitx5/rime"; do
            [[ $(stat -c %a "$dir") == 700 ]]
        done
    )
done
echo 'PASS  private Fcitx5 directories and Rime preset modes under three umasks'
for pass in 1 2; do
    fresh
    configure_input
    check "$config/environment.d/fcitx5.conf" GTK_IM_MODULE=wayland
    check "$config/environment.d/fcitx5.conf" XMODIFIERS=@im=fcitx
    check "$config/autostart/org.fcitx.Fcitx5.desktop" Exec=fcitx5
    check "$rime/default.custom.yaml" F4
    check "$rime/rime_ice.custom.yaml" 'switches/@0/reset'
    check "$rime/default.custom.yaml" 'ascii_composer/switch_key/Shift_L'
    [[ $(sed -n 's/^    - schema: //p' "$rime/default.custom.yaml" | paste -sd ' ') == 'rime_ice pinyin_simp luna_pinyin double_pinyin_mspy' ]]
    check "$rime/custom_phrase.txt" personal
    check "$rime/pinyin_simp.userdb/data" learned
    check "$rime/sync/id" device
    check "$rime/cn_dicts/base.dict.yaml" sample
    if (( pass == 2 )); then [[ -z $backup ]]; fi
done
echo 'PASS  Fedora Wayland, local Git clone, F4 order, user data and rerun'

# Ubuntu must select Fcitx5 through im-config and use the APT frontends.
for platform in ubuntu:24.04 ubuntu:26.04; do
    use_platform "$platform"
    fresh
    echo 'run_im ibus' > "$HOME/.xinputrc"
    rm -f "$config/autostart/org.fcitx.Fcitx5.desktop"
    : > "$root/packages"
    groups=6 ice=yes session=wayland
    plan
    install_packages
    check "$root/packages" 'apt-get install -y --no-remove'
    check "$root/packages" 'im-config fcitx5-config-qt'
    check "$root/packages" 'librime-plugin-lua'
    configure_input
    check "$backup/home/.xinputrc" 'run_im ibus'
    check "$HOME/.xinputrc" 'run_im fcitx5'
    check "$config/environment.d/fcitx5.conf" GTK_IM_MODULE=wayland
    [[ ! -e $config/autostart/org.fcitx.Fcitx5.desktop ]]
    echo "PASS  $platform Wayland, im-config and Rime Ice"
done

# Only the specific Ubuntu 26.04 journald failure may fall back to a manual selection.
use_platform ubuntu:26.04
ice=no
echo 'run_im ibus' > "$HOME/.xinputrc"
fresh
im_error='Failed to create stream fd: No such file or directory'
configure_input 2>"$root/im-warning"
check "$root/im-warning" 'cannot reach journald'
check "$backup/home/.xinputrc" 'run_im ibus'
grep -Fxq 'run_im fcitx5' "$HOME/.xinputrc"
for platform in ubuntu:24.04 ubuntu:26.04; do
    use_platform "$platform"
    fresh
    echo 'run_im ibus' > "$HOME/.xinputrc"
    if [[ $platform == ubuntu:26.04 ]]; then im_error='Permission denied'; fi
    if (configure_input) 2>"$root/im-failure"; then die "Ignored im-config failure on $platform"; fi
    check "$root/im-failure" "$im_error"
    check "$HOME/.xinputrc" 'run_im ibus'
done
unset im_error
echo 'PASS  Ubuntu 26.04 missing journal fallback and unrelated im-config errors'

# Check the independent groups and optional packages on all targets.
apt-cache() { printf 'Package: eza\nPackage: niri\nPackage: noctalia\n'; }
dnf() { printf 'niri\nmpd\nnoctalia\n'; }
have() { [[ $1 != ghostty ]] && command -v "$1" >/dev/null 2>&1; }
for platform in "${platforms[@]}"; do
    use_platform "$platform"
    for groups in 4 5 7 8 9; do
        nerd=yes
        plan
        : > "$root/packages"
        install_packages 2>"$root/warnings"
        case $groups in
            4)
                check "$root/packages" 'foot fuzzel wl-clipboard'
                check "$root/packages" 'niri'
                check "$root/packages" 'noctalia'
                check "$root/packages" 'python3-pyudev'
                check "$root/warnings" 'luciole unavailable'
                check "$root/warnings" 'ghostty unavailable'
                if grep -q 'ghostty' "$root/packages"; then die "Installed missing optional package"; fi ;;
            5) check "$root/packages" 'fontconfig'; check "$root/packages" 'unzip' ;;
            7) check "$root/packages" 'latexmk'; check "$root/packages" 'texlive-xetex' ;;
            8) check "$root/packages" 'mpc ncmpcpp'; check "$root/packages" 'mpd' ;;
            9) check "$root/packages" 'qutebrowser' ;;
        esac
    done
done
echo 'PASS  Wayland, fonts, TeX, music, browser and unavailable optional packages'

(
    groups=4
    have() { [[ $1 != ffmpeg && $1 != ffprobe ]]; }
    use_platform fedora:45
    plan
    [[ " ${packages[*]} " == *' ffmpeg-free '* ]]
    use_platform debian:13
    plan
    [[ " ${packages[*]} " == *' ffmpeg '* ]]
    have() { return 0; }
    plan
    [[ " ${packages[*]} " != *ffmpeg* ]]
)
echo 'PASS  distribution FFmpeg selection and existing multimedia tools'

(
    groups=1 login=no
    use_platform fedora:45
    have() { return 0; }
    plan
    [[ " ${packages[*]} " != *' nodejs '* && " ${packages[*]} " != *' npm '* ]]
    have() { [[ $1 != node && $1 != npm ]]; }
    plan
    [[ " ${packages[*]} " == *' nodejs npm '* ]]
)
echo 'PASS  reuse installed Node.js and npm, install both when missing'

# No external downloads: use local archives to exercise curl/unzip failure paths.
font_dir="$data/fonts/0xProto"
mkdir -p "$font_dir" "$root/ttf"
regular=0xProtoNerdFont-Regular.ttf
echo original > "$font_dir/$regular"
curl() { cp "$root/download" "$work/font.zip"; }
fc-scan() { if grep -q '^valid$' "$3"; then echo '0xProto Nerd Font'; fi; }
fc-cache() { [[ -s $1/$regular ]]; }
fc-match() { echo '0xProto Nerd Font'; }
fresh
if (install_font) 2>/dev/null; then die 'Unexpected success after download failure'; fi
echo corrupt > "$root/download"
fresh
if (install_font) 2>/dev/null; then die 'Accepted corrupt archive'; fi
echo valid > "$root/ttf/$regular"
echo invalid > "$root/ttf/0xProtoNerdFont-Z.ttf"
zip -qj "$root/assets.zip" "$root/ttf/"*.ttf
cp "$root/assets.zip" "$root/download"
fresh
if (install_font) 2>/dev/null; then die 'Accepted corrupt font'; fi
check "$font_dir/$regular" original
zip -qj "$root/good.zip" "$root/ttf/$regular"
cp "$root/good.zip" "$root/download"
fresh
install_font
check "$backup/data/fonts/0xProto/$regular" original
check "$font_dir/$regular" valid
fresh
install_font
[[ -z $backup ]]
echo 'PASS  failed font download, corrupt ZIP, invalid face, backup and rerun'

# Exercise the actual menu across separate processes. Interrupt configuration
# first, then fail a later download, and retry with exactly the same choices.
if (( EUID != 0 )); then
    (
        export HOME="$root/recovery home"
        export XDG_CONFIG_HOME="$HOME/custom config" XDG_DATA_HOME="$HOME/data" XDG_STATE_HOME="$HOME/state"
        profile="$XDG_CONFIG_HOME/fcitx5/profile"
        envfile="$XDG_CONFIG_HOME/environment.d/fcitx5.conf"
        words="$XDG_DATA_HOME/fcitx5/rime"
        font="$XDG_DATA_HOME/fonts/0xProto/$regular"
        backups="$XDG_STATE_HOME/post-install"
        mkdir -p "${profile%/*}" "$envfile" "$words/user.userdb" "${font%/*}"
        echo original-profile > "$profile"
        echo learned > "$words/user.userdb/data"
        echo personal > "$words/custom_phrase.txt"
        echo original-font > "$font"
        echo 'run_im ibus' > "$HOME/.xinputrc"

        curl() {
            [[ $* == *'/0xProto.zip'* ]] || die 'Unexpected download'
            [[ -f $TMPDIR/font-ready ]] || return 22
            cp "$TMPDIR/good.zip" "$work/font.zip"
        }
        chezmoi() { echo applied >> "$TMPDIR/applied"; }
        export regular
        export -f curl fc-scan fc-cache fc-match im-config dnf apt-cache chezmoi
        answers=$'5 6 8\ny\ny\ny\ny\ny'
        retry() { ./post-install.sh <<< "$answers" >"$root/retry.log" 2>&1; }

        if retry; then die 'Ignored a directory in place of a config file'; fi
        check "$root/retry.log" "Expected a file at $envfile"
        [[ -d $envfile && ! -e $root/applied ]]
        check "$profile" 'DefaultIM=rime'
        check "$backups"/backup.*/config/fcitx5/profile original-profile
        rmdir "$envfile"

        if retry; then die 'Ignored an interrupted font download'; fi
        check "$root/retry.log" 'Cannot download 0xProto'
        check "$envfile" 'GTK_IM_MODULE=wayland'
        check "$font" original-font
        [[ ! -e $HOME/Music && ! -e $root/applied ]]
        touch "$root/font-ready"
        retry || { cat "$root/retry.log"; die 'Retry did not finish'; }
        check "$font" valid
        check "$backups"/backup.*/data/fonts/0xProto/"$regular" original-font
        [[ -d $HOME/Music && $(wc -l < "$root/applied") == 1 ]]
        retry || { cat "$root/retry.log"; die 'Repeat installation failed'; }
        if grep -Fq 'Backup:' "$root/retry.log"; then die 'Redundant backup on rerun'; fi
        originals=("$backups"/backup.*/config/fcitx5/profile)
        [[ ${#originals[@]} == 1 ]]
        check "${originals[0]}" original-profile
        check "$words/user.userdb/data" learned
        check "$words/custom_phrase.txt" personal
        check "$words/default.custom.yaml" rime_ice
        echo 'PASS  menu recovery after a path conflict and failed download, original backups and user data'
    )
fi

# Run the APT-based release installer against synthetic, local GitHub assets.
# Both compressed payloads are real, and verification uses real SHA-256.
use_platform debian:13
groups=1 login=no
plan
assets="$root/assets"
mkdir -p "$assets/nvim-linux-$nvim_arch/bin" "$HOME/.local/bin"
echo previous > "$HOME/.local/bin/nvim"
cat > "$assets/nvim-linux-$nvim_arch/bin/nvim" <<'STUB'
#!/usr/bin/env bash
[[ $* == *'nvim-0.12'* ]]
STUB
chmod +x "$assets/nvim-linux-$nvim_arch/bin/nvim"
tar -C "$assets" -czf "$assets/nvim-linux-$nvim_arch.tar.gz" "nvim-linux-$nvim_arch"
cli="tree-sitter-linux-$ts_arch.gz"
make_cli() { printf '#!/bin/sh\necho tree-sitter %s\n' "$1" | gzip > "$assets/$cli"; }
curl() {
    local output url asset hash header='' args=" $* "
    [[ $args != *'test-token'* ]] || die 'Token in curl command line'
    while (( $# )); do
        if [[ $1 == -o ]]; then output=$2; shift 2; else url=$1; shift; fi
    done
    case "$url" in
        https://api.github.com/repos/neovim/neovim/releases/latest) asset="nvim-linux-$nvim_arch.tar.gz" ;;
        https://api.github.com/repos/tree-sitter/tree-sitter/releases/latest) asset=$cli ;;
        https://github.com/*/releases/download/v1.2.3/*)
            [[ $args != *' -H '* ]] || die 'Unexpected header on asset download'
            cp "$assets/${url##*/}" "$output"; return ;;
        *) die "Unexpected URL: $url" ;;
    esac
    [[ $args == *' -H @- '* && ! $args =~ [[:space:]]-[a-zA-Z]*L && $args != *--location* ]] ||
        die 'Unsafe API request'
    IFS= read -r header
    [[ $header == "$expected_header" ]] || die 'Incorrect GitHub API header'
    if [[ ${denied:-no} == yes ]]; then printf 403; return 22; fi
    hash=$(sha256sum "$assets/$asset")
    if [[ $asset == "$cli" && $corrupt == yes ]]; then hash=$(printf '%064d' 0); fi
    printf '{"tag_name":"v1.2.3","assets":[{"name":"%s","digest":"sha256:%s"}]}' "$asset" "${hash%% *}" > "$output"
}
make_cli 0.26.1
expected_header=''
fresh
if (denied=yes; install_apt_editor) >"$root/err" 2>&1; then die 'Ignored HTTP 403'; fi
check "$root/err" 'neovim/neovim (HTTP 403)'
check "$HOME/.local/bin/nvim" previous
corrupt=yes
fresh
if (install_apt_editor) >"$root/err" 2>&1; then die 'Bad checksum accepted'; fi
check "$root/err" 'Checksum mismatch'
check "$HOME/.local/bin/nvim" previous
corrupt=no
make_cli 0.25.0
fresh
if (install_apt_editor) >"$root/err" 2>&1; then die 'Old CLI accepted'; fi
check "$root/err" 'requires tree-sitter-cli'
check "$HOME/.local/bin/nvim" previous
make_cli 0.26.1
release_token=test-token
expected_header='Authorization: Bearer test-token'
fresh
install_apt_editor
check "$backup/home/.local/bin/nvim" previous
[[ -x $HOME/.local/bin/nvim && -x $HOME/.local/bin/tree-sitter ]]
[[ $("$HOME/.local/bin/tree-sitter" --version) == 'tree-sitter 0.26.1' ]]
fresh
install_apt_editor
[[ -z $backup ]]
echo 'PASS  GitHub API authentication, HTTP 403, downloads, checksums, minimum versions, links, backup and rerun'

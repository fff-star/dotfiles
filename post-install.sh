#!/usr/bin/env bash
# Run as your desktop user. Only the package manager needs sudo.
set -euo pipefail

die() { printf 'Error: %s\n' "$*" >&2; exit 1; }
warn() { printf 'Warning: %s\n' "$*" >&2; }
have() { command -v "$1" >/dev/null 2>&1; }
repo=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)

select_platform() {
    case $ID in
        debian) manager=apt-get ;;
        ubuntu)
            case ${VERSION_ID:-} in
                24.04|26.04) manager=apt-get ;;
                *) die "Unsupported Ubuntu release. Use Ubuntu 24.04 or 26.04 LTS." ;;
            esac ;;
        fedora) manager=dnf ;;
        *) die "Supported systems: Debian, Fedora and Ubuntu 24.04/26.04 LTS." ;;
    esac
}

ask() {
    local reply
    while true; do
        printf '%s ' "$1"
        IFS= read -r reply || die "Input closed. Stopping."
        case ${reply,,} in
            y|yes) return 0 ;;
            n|no) return 1 ;;
            '') if [[ $2 == y ]]; then return 0; else return 1; fi ;;
            q|quit) exit 0 ;;
            *) echo "Enter yes, no or q." ;;
        esac
    done
}

selected() { [[ " $groups " == *" $1 "* ]]; }

menu() {
    local line item default_groups=1 scope="all of this checkout's dotfiles"
    local -a choices
    cat <<EOF

Post-install  /  $PRETTY_NAME

  1  Core tools  Zsh, tmux, fzf, fd, bat, eza, zoxide, Neovim and plugin tools
                 C/C++ with GCC, Clang, CMake, Ninja and GDB
  2  Rust        Rust compiler and Cargo
  3  Go          Go toolchain
  4  Wayland     foot, fuzzel, display menu, recording and clipboard tools
                 niri, Noctalia, Luciole and Ghostty where available
  5  Fonts       CJK, emoji, Inter, JetBrains Mono and optional 0xProto Nerd Font
  6  Chinese     Fcitx5, Rime, GTK/Qt, optional Rime Ice
  7  Documents   Zathura, XeLaTeX, Chinese TeX and latexmk (large)
  8  Music       MPD, mpc, ncmpcpp and music directories
  9  Browser     qutebrowser

Enter numbers, e.g. 1 2 6, or 'all' for 1-9. Use q to quit.
EOF
    while true; do
        printf 'Select [%s]: ' "$default_groups"
        IFS= read -r line || die "Input closed. Stopping."
        case ${line,,} in
            q|quit) exit 0 ;;
            all) line='1 2 3 4 5 6 7 8 9' ;;
            '') line=$default_groups ;;
        esac
        read -ra choices <<< "${line//,/ }"
        groups=''
        for item in "${choices[@]}"; do
            case $item in
                [1-9]) selected "$item" || groups="${groups:+$groups }$item" ;;
                *) groups=''; break ;;
            esac
        done
        [[ -n $groups ]] && break
        echo "Choose numbers from 1 to 9."
    done

    apply_dotfiles=no
    if [[ $groups == 1 ]]; then scope="only the core shell, editor and CLI dotfiles"; fi
    if ask "Apply $scope with chezmoi after installation? [y/N]" n; then
        apply_dotfiles=yes
    fi
    login=no nerd=no ice=no session=wayland
    if selected 1 && [[ ${SHELL:-} != */zsh ]] && ask "Make Zsh your login shell? [y/N]" n; then
        login=yes
    fi
    if selected 5 && ask "Download 0xProto Nerd Font from GitHub for foot and Ghostty? [Y/n]" y; then
        nerd=yes
    fi
    if selected 6; then
        if ask "Download Rime Ice (dictionaries and Lua from iDvel/rime-ice) and put it first? [Y/n]" y; then
            ice=yes
        fi
        local default=y hint='Y/n'
        if [[ ${XDG_SESSION_TYPE:-} == x11 ]]; then default=n; hint='y/N'; fi
        if ! ask "Use Wayland settings for niri/GNOME? No selects X11. [$hint]" "$default"; then
            session=x11
        fi
    fi
}

# Packages in optional[] vary by release or require a repository the user
# already enabled. Never add a repository or silently skip a required engine.
add() {
    local package
    for package; do
        if [[ " ${packages[*]} " != *" $package "* ]]; then packages+=("$package"); fi
    done
}
distro_packages() {
    local -a names
    if [[ $manager == apt-get ]]; then read -ra names <<< "$1"; else read -ra names <<< "$2"; fi
    add "${names[@]}"
}

plan() {
    packages=() optional=()
    if selected 1; then
        add git ca-certificates zsh tmux fzf fd-find bat zoxide ripgrep file chafa bash-completion jq btop
        optional+=(lazygit yazi)
        have curl || add curl
        distro_packages 'vim' 'vim-X11 eza'
        if [[ $manager == apt-get ]]; then optional+=(eza); fi
        if [[ $login == yes ]]; then distro_packages passwd util-linux; fi
        add make gcc unzip tar gzip python3 python3-pip
        # Fedora's versioned nodejs*-bin packages can conflict with nodejs.
        have node || add nodejs
        have npm || add npm
        if [[ $manager == apt-get ]]; then
            add python3-pynvim python3-venv
            case $(uname -m) in
                x86_64) nvim_arch=x86_64 ts_arch=x64 ;;
                arm64|aarch64) nvim_arch=arm64 ts_arch=arm64 ;;
                *) die "No supported upstream editor binaries for $(uname -m). Deselect group 1." ;;
            esac
        else
            add neovim python3-neovim tree-sitter-cli
        fi
        add clang cmake ninja-build gdb
        distro_packages 'build-essential pkg-config' 'gcc-c++ pkgconf-pkg-config'
    fi
    if selected 2; then
        add cargo
        distro_packages rustc rust
    fi
    if selected 3; then distro_packages golang-go golang; fi
    if selected 4; then
        add foot fuzzel wl-clipboard grim slurp brightnessctl wireplumber xdg-desktop-portal-gtk
        add python3 python3-pyudev jq
        distro_packages 'libnotify-bin libglib2.0-bin libgtk-3-bin imagemagick' 'libnotify glib2 gtk3 ImageMagick'
        optional+=(niri xwayland-satellite noctalia luciole gnome-system-monitor
                   wl-mirror wf-recorder xdg-desktop-portal-gnome)
        have ghostty || optional+=(ghostty)
        # Do not replace an existing Fedora multimedia stack with ffmpeg-free.
        if ! have ffmpeg || ! have ffprobe; then
            distro_packages ffmpeg ffmpeg-free
        fi
    fi
    if selected 5; then
        add fontconfig
        distro_packages 'fonts-noto-cjk fonts-noto-color-emoji' 'google-noto-sans-cjk-fonts google-noto-color-emoji-fonts'
        if [[ $manager == apt-get ]]; then
            optional+=(fonts-inter fonts-jetbrains-mono)
        else
            optional+=(rsms-inter-fonts jetbrains-mono-fonts twitter-twemoji-fonts)
        fi
        if [[ $nerd == yes ]]; then
            add unzip ca-certificates diffutils
            have curl || add curl
        fi
    fi
    if selected 6; then
        add fcitx5 fcitx5-rime diffutils findutils
        distro_packages 'fonts-noto-cjk' 'google-noto-sans-cjk-fonts'
        distro_packages 'im-config fcitx5-config-qt fcitx5-modules fcitx5-frontend-all fcitx5-frontend-gtk2' \
            'fcitx5-configtool fcitx5-gtk2 fcitx5-gtk3 fcitx5-gtk4 fcitx5-qt5 fcitx5-qt6 fcitx5-autostart'
        distro_packages 'rime-prelude rime-data-luna-pinyin rime-data-pinyin-simp rime-data-double-pinyin rime-data-stroke' brise
        if [[ $ice == yes ]]; then
            add git ca-certificates
            distro_packages librime-plugin-lua librime-lua
        fi
    fi
    if selected 7; then
        add zathura zathura-pdf-poppler latexmk
        distro_packages 'texlive-xetex texlive-lang-chinese texlive-latex-extra' 'texlive-xetex texlive-collection-langchinese texlive-collection-latexextra'
    fi
    if selected 8; then
        add mpc ncmpcpp
        if [[ $manager == apt-get ]]; then add mpd; else optional+=(mpd); fi
    fi
    if selected 9; then add qutebrowser; fi
}

summary() {
    printf '\nSelected: %s\n' "$groups"
    if (( ${#packages[@]} )); then
        if [[ $ID == ubuntu ]]; then echo "Some packages require the Ubuntu Universe repository."; fi
        printf '%s packages: %s\n' "$manager" "${packages[*]}"
        if (( ${#optional[@]} )); then printf 'If available: %s\n' "${optional[*]}"; fi
    fi
    if selected 1 && [[ $manager == apt-get ]]; then
        echo "Download Neovim and Tree-sitter CLI from GitHub Releases. Verify SHA-256."
        echo "Back up and replace existing nvim and tree-sitter commands in $HOME/.local/bin."
    fi
    if [[ $login == yes ]]; then echo "Change login shell to Zsh."; fi
    if [[ $nerd == yes ]]; then echo "Download and install 0xProto in $data/fonts."; fi
    if selected 6; then
        echo "Set up Fcitx5 for $session (US keyboard + Rime). Keep IBus installed."
        echo "Set login environment, autostart, profile and Rime F4 menu. Rime Ice: $ice."
        echo "Update Fcitx5 shortcuts, profile and Rime key bindings. Set Ice defaults only when selected."
        if [[ $manager == apt-get ]]; then
            echo "Select fcitx5 via im-config (~/.xinputrc)."
        else
            echo "Enable Fcitx5 via XDG autostart."
        fi
        echo "Back up changed input files under $state/post-install before replacement."
        echo "Leave learned words, sync data and unrelated files in place."
    fi
    if selected 8; then echo "Prepare Music, playlists and lyrics directories."; fi
    if [[ $apply_dotfiles == yes && $groups == 1 ]]; then
        echo "Apply only shell, editor and CLI dotfiles from $repo with chezmoi."
    elif [[ $apply_dotfiles == yes ]]; then
        echo "Run chezmoi apply from $repo (prompt on existing changes)."
        echo "Use ~/.config/niri -> niri-noctalia, user services and local Noctalia plugins."
        if [[ -d $HOME/.config/niri && ! -L $HOME/.config/niri ]]; then
            echo "An existing niri directory needs a separate confirmation and backup before migration."
        fi
    fi
}

install_packages() {
    local pkg available
    (( ${#packages[@]} )) || return 0
    have sudo || die "Install sudo and give your normal user package installation access."
    have "$manager" || die "Missing $manager."
    if [[ $manager == apt-get ]]; then sudo apt-get update; fi
    if (( ${#optional[@]} )); then
        if [[ $manager == dnf ]]; then
            available=$(dnf -q repoquery --queryformat '%{name}\n' "${optional[@]}") || die "DNF repository query failed."
        else
            available=$(apt-cache dumpavail | sed -n 's/^Package: //p') || die "APT repository query failed."
        fi
        for pkg in "${optional[@]}"; do
            if grep -Fxq "$pkg" <<< "$available"; then add "$pkg"
            else warn "$pkg unavailable in enabled repositories. Skipping it."; fi
        done
    fi
    if [[ $manager == apt-get ]]; then
        sudo apt-get install -y --no-remove "${packages[@]}"
    else
        sudo dnf install -y "${packages[@]}"
    fi
}

# Replace individual files atomically. Preserve the old directory structure
# in one private backup per run, including symlinks. Never mirror/delete trees.
put() {
    local src=$1 dest=$2 key=$3 mode=${4:-0600} tmp
    if [[ -L $src ]]; then
        if [[ -L $dest && $(readlink "$src") == "$(readlink "$dest")" ]]; then return 0; fi
    elif [[ -f $dest ]] && cmp -s -- "$src" "$dest"; then
        return 0
    fi
    if [[ -e $dest || -L $dest ]]; then
        [[ -f $dest || -L $dest ]] || die "Expected a file at $dest."
        if [[ -z $backup ]]; then
            mkdir -p "$state/post-install"
            backup=$(mktemp -d "$state/post-install/backup.XXXXXXXX")
            echo "Backup: $backup"
        fi
        mkdir -p "$backup/${key%/*}"
        cp -a -- "$dest" "$backup/$key"
    fi
    mkdir -p "${dest%/*}"
    tmp=$(mktemp "${dest%/*}/.post-install.XXXXXXXX")
    if [[ -L $src ]]; then
        ln -sfT -- "$(readlink "$src")" "$tmp"
    else
        cp -- "$src" "$tmp"
        chmod "$mode" "$tmp"
    fi
    mv -fT -- "$tmp" "$dest"
}

# GitHub publishes a SHA-256 digest alongside each stable release asset.
release_asset() {
    local project=$1 asset=$2 dest=$3 meta="$work/$2.json" digest tag
    # Pass the optional header through stdin, only to the API, without redirects.
    local auth='' status
    if [[ -n ${release_token:-} ]]; then auth="Authorization: Bearer $release_token"; fi
    if ! status=$(curl -q -fsS --retry 3 --proto '=https' -H @- -w '%{http_code}' \
        -o "$meta" "https://api.github.com/repos/$project/releases/latest" <<< "$auth"); then
        case $status in
            403|429) die "GitHub API denied $project (HTTP $status). Check access or rate limits and retry later." ;;
            *) die "Cannot query $project releases (HTTP ${status:-unknown})." ;;
        esac
    fi
    tag=$(jq -er '.tag_name' "$meta") || die "Missing release tag for $project."
    [[ $tag =~ ^v[0-9]+\.[0-9]+\.[0-9]+$ ]] || die "Unexpected release tag: $tag"
    digest=$(jq -er --arg name "$asset" '.assets[] | select(.name == $name) | .digest' "$meta") ||
        die "Missing release asset or checksum: $asset"
    [[ $digest =~ ^sha256:[0-9a-f]{64}$ ]] || die "No SHA-256 digest for $asset."
    echo "Downloading $project $tag ($asset)"
    curl -fsSL --retry 3 --proto '=https' -o "$dest" "https://github.com/$project/releases/download/$tag/$asset" ||
        die "Cannot download $asset."
    printf '%s  %s\n' "${digest#sha256:}" "$dest" | sha256sum --check --status ||
        die "Checksum mismatch for $asset."
}

check_editor() {
    local nvim=$1 cli=$2 version
    NVIM_LOG_FILE="$work/nvim.log" "$nvim" --clean --headless '+if !has("nvim-0.12") | cquit | endif' +qa ||
        die "This checkout requires Neovim 0.12.0 or newer."
    version=$("$cli" --version) || die "Cannot run tree-sitter."
    [[ $version =~ ^tree-sitter[[:space:]]+([0-9]+\.[0-9]+\.[0-9]+) ]] ||
        die "Unrecognized Tree-sitter version: $version"
    printf '0.26.1\n%s\n' "${BASH_REMATCH[1]}" | sort -VC ||
        die "This checkout requires tree-sitter-cli 0.26.1 or newer."
}

install_apt_editor() {
    local root="$HOME/.local/opt/post-install" bin="$HOME/.local/bin" dest tool
    release_asset neovim/neovim "nvim-linux-$nvim_arch.tar.gz" "$work/nvim.tar.gz"
    release_asset tree-sitter/tree-sitter "tree-sitter-linux-$ts_arch.gz" "$work/tree-sitter.gz"
    # Both programs live in one versioned directory. Keep the Neovim runtime
    # next to its executable, and don't change either link until both work.
    dest="$root/$(cd "$work" && sha256sum nvim.tar.gz tree-sitter.gz | sha256sum | cut -d' ' -f1)"
    if [[ ! -d $dest ]]; then
        mkdir -p "$root" "$work/editor"
        tar -xzf "$work/nvim.tar.gz" -C "$work/editor" --strip-components=1 --no-same-owner
        gzip -dc "$work/tree-sitter.gz" > "$work/editor/bin/tree-sitter"
        chmod +x "$work/editor/bin/tree-sitter"
        mv -T "$work/editor" "$dest"
    fi
    check_editor "$dest/bin/nvim" "$dest/bin/tree-sitter"
    for tool in nvim tree-sitter; do
        [[ ! -d $bin/$tool ]] || die "Expected a file at $bin/$tool."
    done
    for tool in nvim tree-sitter; do
        ln -s "$dest/bin/$tool" "$work/$tool.link"
        put "$work/$tool.link" "$bin/$tool" "home/.local/bin/$tool"
    done
    echo "Installed in $bin. Open a new shell or run: export PATH=\"\$HOME/.local/bin:\$PATH\""
}

stage_ice() {
    local source="$work/ice" item
    git clone --depth 1 https://github.com/iDvel/rime-ice.git "$source" ||
        die "Cannot download Rime Ice. No user input settings changed. Retry or select the stock schemas."
    echo "Rime Ice revision: $(git -C "$source" rev-parse --short HEAD)"
    # Use the distro's default.yaml and stock schemas. Import only the files
    # needed by full pinyin, without upstream user settings or custom phrases.
    for item in cn_dicts en_dicts lua opencc {rime_ice,melt_eng,radical_pinyin}.{dict,schema}.yaml symbols{,_caps}_v.yaml; do
        [[ -e $source/$item && ! -L $source/$item ]] || die "Rime Ice is missing $item."
        cp -R -- "$source/$item" "$work/rime/"
    done
    [[ -s $work/rime/cn_dicts/base.dict.yaml && -s $work/rime/rime_ice.schema.yaml ]] ||
        die "Incomplete Rime Ice download."
    [[ -z $(find "$work/rime" -type l -print -quit) ]] || die "Unexpected symlink in Rime Ice."
}

configure_input() {
    local rime="$data/fcitx5/rime" file rel gtk=wayland
    local defaults="$repo/.chezmoitemplates/rime-default.yaml"
    local ice_patch="$repo/dot_local/share/private_fcitx5/private_rime/create_rime_ice.custom.yaml"
    local hotkeys="$repo/dot_config/private_fcitx5/private_config"
    [[ -s $defaults && -s $hotkeys ]] || die "Missing input presets. Run from the complete checkout."
    if [[ $ice == yes && ! -s $ice_patch ]]; then die "Missing Rime Ice preset."; fi
    mkdir -p "$work/rime"
    if [[ $ice == yes ]]; then stage_ice; fi
    if [[ $manager == apt-get ]] && ! grep -Eq '^run_im[[:space:]]+fcitx5[[:space:]]*$' "$HOME/.xinputrc" 2>/dev/null; then
        # Generate the distro file in isolation, even for an existing custom .xinputrc.
        mkdir -p "$work/im-config"
        if ! HOME="$work/im-config" LC_ALL=C im-config -n fcitx5 2>"$work/im-config.err"; then
            # Ubuntu 26.04's im-config 0.62 exits when systemd-cat cannot reach journald.
            if [[ $ID == ubuntu && $VERSION_ID == 26.04 &&
                  $(<"$work/im-config.err") == 'Failed to create stream fd: No such file or directory' ]]; then
                warn "im-config cannot reach journald. Writing run_im fcitx5 to .xinputrc directly."
                echo 'run_im fcitx5' > "$work/im-config/.xinputrc"
            else
                die "im-config failed: $(<"$work/im-config.err")"
            fi
        else
            cat "$work/im-config.err" >&2
        fi
        grep -Eq '^run_im[[:space:]]+fcitx5[[:space:]]*$' "$work/im-config/.xinputrc" || die "im-config did not select Fcitx5."
    fi
    cat > "$work/profile" <<'EOF'
[Groups/0]
Name=Default
Default Layout=us
DefaultIM=rime

[Groups/0/Items/0]
Name=keyboard-us

[Groups/0/Items/1]
Name=rime

[GroupOrder]
0=Default
EOF
    if [[ $ice == yes ]]; then
        cp -- "$defaults" "$work/default.custom.yaml"
    else
        sed '/^    - schema: rime_ice$/d' "$defaults" > "$work/default.custom.yaml"
    fi
    if [[ $session == x11 ]]; then gtk=fcitx; fi
    cat > "$work/fcitx5.conf" <<EOF
GTK_IM_MODULE=$gtk
QT_IM_MODULE=fcitx
XMODIFIERS=@im=fcitx
INPUT_METHOD=fcitx
SDL_IM_MODULE=fcitx
EOF
    cat > "$work/autostart" <<'EOF'
[Desktop Entry]
Type=Application
Name=Fcitx 5
TryExec=fcitx5
Exec=fcitx5
NoDisplay=true
EOF

    # Keep newly created input directories private. Leave existing modes alone.
    mkdir -p "$config" "$data"
    (umask 077; mkdir -p "$config/fcitx5" "$rime")
    find "$work/rime" -type f -print0 > "$work/files"
    while IFS= read -r -d '' file; do
        rel=${file#"$work/rime/"}
        put "$file" "$rime/$rel" "data/fcitx5/rime/$rel"
    done < "$work/files"
    # Like chezmoi, let the user's umask set the mode of these create-only
    # presets inside the private Rime directory (e.g. 0644 or 0664).
    if [[ $ice == yes ]]; then
        put "$ice_patch" "$rime/rime_ice.custom.yaml" data/fcitx5/rime/rime_ice.custom.yaml '=rw'
    fi
    put "$work/default.custom.yaml" "$rime/default.custom.yaml" data/fcitx5/rime/default.custom.yaml '=rw'
    put "$hotkeys" "$config/fcitx5/config" config/fcitx5/config
    put "$work/profile" "$config/fcitx5/profile" config/fcitx5/profile
    put "$work/fcitx5.conf" "$config/environment.d/fcitx5.conf" config/environment.d/fcitx5.conf
    if [[ -f $work/im-config/.xinputrc ]]; then
        put "$work/im-config/.xinputrc" "$HOME/.xinputrc" home/.xinputrc
    elif [[ $manager == dnf ]]; then
        put "$work/autostart" "$config/autostart/org.fcitx.Fcitx5.desktop" config/autostart/org.fcitx.Fcitx5.desktop
    fi
    echo "Log out and back in. Use Ctrl+Space for Rime, then F4 for schemas."
    echo "First deployment can take a few minutes. If needed, use Fcitx5 > Rime > Deploy."
}

install_font() {
    local file
    curl -fL --retry 2 -o "$work/font.zip" https://github.com/ryanoasis/nerd-fonts/releases/latest/download/0xProto.zip ||
        die "Cannot download 0xProto. Installed fonts were left unchanged."
    unzip -qj "$work/font.zip" '0xProtoNerdFont-*.ttf' -d "$work/font" ||
        die "Invalid 0xProto archive."
    [[ -s $work/font/0xProtoNerdFont-Regular.ttf ]] || die "Missing regular 0xProto font."
    # Validate the whole archive before replacing even one installed face.
    for file in "$work"/font/*.ttf; do
        [[ ! -L $file && $(fc-scan -f '%{family}' "$file") == *'0xProto Nerd Font'* ]] ||
            die "Invalid 0xProto font: ${file##*/}"
    done
    for file in "$work"/font/*.ttf; do
        put "$file" "$data/fonts/0xProto/${file##*/}" "data/fonts/0xProto/${file##*/}"
    done
    fc-cache "$data/fonts/0xProto"
    if [[ $(fc-match -f '%{family}' '0xProto Nerd Font') != *'0xProto Nerd Font'* ]]; then
        warn "0xProto was copied but fontconfig could not match it. Check your font search paths."
    fi
}

# Limit group 1 to the same targets for both apply and verify.
core_chezmoi() {
    local -a targets=(
        "$HOME"/.{zshrc,zimrc,p10k.zsh,vimrc}
        "$HOME"/.config/{bat,btop,lazygit,nvim,tmux,yazi}
        "$HOME"/.local/bin/fzf-preview.sh
    )
    # Respect the Bash opt-out in .chezmoiignore.
    if [[ -e $HOME/.bashrc || ! -e $HOME/.bashrc.bak ]]; then targets+=("$HOME/.bashrc"); fi
    chezmoi --source "$repo" "$@" "${targets[@]}"
}

# chezmoi now manages niri as a symlink. Keep the entire old tree, including
# files outside version control, and restore it if applying the checkout fails.
apply_checkout() {
    local target="$HOME/.config/niri" saved='' rc
    if [[ ${groups:-} == 1 ]]; then
        mkdir -p "$HOME/.config" "$HOME/.local/bin" || return 1
        core_chezmoi apply --less-interactive
        return
    fi
    if [[ -d $target && ! -L $target ]]; then
        saved=$(mktemp -d "$HOME/.config/niri-backup.XXXXXXXX") || return 1
        mv -T -- "$target" "$saved/niri" || return 1
        echo "Previous niri configuration saved in $saved/niri"
        # Match the checkout before apply. Otherwise chezmoi considers the
        # moved directory a user deletion and asks a second time on /dev/tty.
        if ! ln -sT -- niri-noctalia "$target"; then
            mv -T -- "$saved/niri" "$target"
            return 1
        fi
    fi
    if chezmoi --source "$repo" apply --less-interactive; then
        if [[ -n $saved && ! -s $target/config.kdl ]]; then
            rc=1
        else
            return 0
        fi
    else
        rc=$?
    fi
    if [[ -n $saved ]]; then
        if [[ -L $target && $(readlink "$target") == niri-noctalia ]]; then
            mv -T -- "$target" "$saved/incomplete-link"
        fi
        if [[ ! -e $target && ! -L $target ]]; then
            mv -T -- "$saved/niri" "$target"
            warn "Restored the original niri directory."
        else
            warn "Unexpected file at $target. Recover the original directory from $saved/niri."
        fi
    fi
    return "$rc"
}

check_desktop() {
    local cfg="$HOME/.config" plugins="$HOME/.local/share/noctalia/plugins"
    if have niri; then niri validate -c "$cfg/niri/config.kdl"; fi
    if have noctalia; then
        noctalia config validate
        noctalia plugins lint "$plugins"/{quick-power,quiet-center,recording}
    else
        warn "Noctalia unavailable. Mod+D uses fuzzel. Apply again after installing Noctalia 5."
    fi
    echo "Start a new niri session for the user services. No running session was restarted."
}

main() {
    local dry=no
    local release_token=${POST_INSTALL_GITHUB_TOKEN:-}
    unset POST_INSTALL_GITHUB_TOKEN
    case ${1:-} in
        --help|-h) echo "Usage: ./post-install.sh [--dry-run]"; return ;;
        --dry-run) dry=yes ;;
        '') ;;
        *) die "Use ./post-install.sh [--dry-run]" ;;
    esac
    (( $# <= 1 )) || die "Too many arguments."
    # shellcheck disable=SC1091
    source /etc/os-release
    select_platform
    config=${XDG_CONFIG_HOME:-$HOME/.config}
    data=${XDG_DATA_HOME:-$HOME/.local/share}
    state=${XDG_STATE_HOME:-$HOME/.local/state}
    menu
    plan
    summary
    if [[ $dry == yes ]]; then echo "Preview only. No changes."; return; fi
    (( EUID != 0 )) || die "Run as your desktop user, without sudo."
    if [[ $apply_dotfiles == yes ]] && ! have chezmoi; then
        die "Applying dotfiles requires chezmoi. Install it first or answer no to skip this step."
    fi
    if [[ $apply_dotfiles == yes && $groups != 1 && -d $HOME/.config/niri && ! -L $HOME/.config/niri ]]; then
        if ! ask "Back up the existing niri directory and switch to the Noctalia symlink? [y/N]" n; then
            echo "Cancelled. No changes."
            return
        fi
    fi
    if ! ask "Proceed? [y/N]" n; then echo "Cancelled. No changes."; return; fi
    work=$(mktemp -d)
    trap 'rm -rf -- "$work"' EXIT
    backup=''
    install_packages
    if selected 1; then
        if [[ $manager == apt-get ]]; then
            install_apt_editor
        else
            check_editor /usr/bin/nvim /usr/bin/tree-sitter
        fi
    fi
    if selected 6; then configure_input; fi
    if [[ $nerd == yes ]]; then install_font; fi
    if selected 8; then mkdir -p "$HOME/Music" "$config/mpd/playlists" "$data/lyrics"; fi
    if [[ $apply_dotfiles == yes ]]; then
        apply_checkout
        if selected 4; then check_desktop; fi
    fi
    if [[ $login == yes ]]; then chsh -s "$(command -v zsh)"; fi
    echo "Done."
}

if [[ ${BASH_SOURCE[0]} == "$0" ]]; then main "$@"; fi

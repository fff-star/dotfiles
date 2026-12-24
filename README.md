# Dotfiles

## Usage

Targets [Debian 13](https://www.debian.org/), [Fedora 44 and 45](https://fedoraproject.org/), [Ubuntu 24.04 LTS and Ubuntu 26.04 LTS](https://ubuntu.com/).

Run as a regular user with [Git](https://git-scm.com/), [curl](https://curl.se/) and [sudo](https://www.sudo.ws/) installed. On Ubuntu, enable Universe first.

```bash
repo=https://codeberg.org/fff-star/dotfiles.git
# repo=https://github.com/fff-star/dotfiles.git

# Install chezmoi and download the dotfiles.
export PATH="$HOME/.local/bin:$PATH"
sh -c "$(curl -fsSL https://get.chezmoi.io)" -- -b "$HOME/.local/bin" init "$repo"

# Run post-install.sh from the chezmoi source directory.
cd "$(chezmoi source-path)" && ./post-install.sh
```

Press Enter at `Select [1]` to install only group 1 (shell and CLI tools, editors and the C/C++ toolchain). To add the Wayland desktop, fonts and Chinese input, enter `1 4 5 6`. Enter `all` for all nine groups.

Run `./post-install.sh --dry-run` to preview a selection. The script asks before installing packages or applying dotfiles. With group 1 alone, opting in to chezmoi applies only the shell, editor and CLI settings and leaves the desktop untouched. Other selections offer to apply the full checkout. The script uses enabled repositories and reports unavailable optional packages.

## Moving from DMS to Noctalia

When upgrading an older desktop checkout, run `./post-install.sh`, include group 4 and opt in to applying the full checkout. If `~/.config/niri` is a directory, the script asks to move it to `~/.config/niri-backup.XXXXXXXX/niri` and link `~/.config/niri` to `niri-noctalia`. It restores the old directory if chezmoi fails. The backup includes files that chezmoi did not manage.

Start a new niri session to load the user services. On systems with Noctalia 5, the checkout includes the Quiet Center, power profile and recording timer plugins. Without Noctalia, Super+D opens fuzzel. Install Noctalia and apply again to enable the shell bindings. Luciole is optional and GTK remains available as a file chooser.

On Fedora 44 with Noctalia 5.4, chezmoi renders compatible settings and plugin manifests. Quiet Center links to the Control Center for media controls when the player API is unavailable. Existing GUI settings are preserved.

The layout uses a 2-pixel focus ring at 125% scaling on the 1920×1080 laptop panel. Review `dot_config/niri-noctalia/layout.kdl` when changing display scale. The proxy block is rendered only if the user's Clash Verge configuration directory exists. The local proxy port is 7897.

| Shortcut | Action |
| --- | --- |
| Super+C | Open Quiet Center |
| Super+P | Select the display mode |
| Super+Print | Toggle recording the focused output |
| Super+Shift+Print | Record a region or stop recording |

Recording uses wf-recorder, FFmpeg and a PipeWire playback monitor. The laptop display menu uses pyudev, fuzzel and wl-mirror. The optional Maple Mono NF CN, WhiteSur and Bibata assets are installed separately.

Existing Noctalia GUI settings and default application associations take priority over the checkout's initial values. The repository omits personal location, wallpaper paths, usage history and learned Rime dictionaries. Group 6 backs up changed Fcitx5 and Rime settings under `~/.local/state/post-install` and uses the same presets as a fresh checkout.

## Configurations

| Category | Software |
| --- | --- |
| Desktop | [niri](https://niri-wm.github.io/niri/), [Noctalia](https://noctalia.dev/), Luciole and GTK |
| Terminals | [foot](https://codeberg.org/dnkl/foot), [Ghostty](https://ghostty.org/) |
| Shells | [Bash](https://www.gnu.org/software/bash/), [Zsh](https://www.zsh.org/) with [Zimfw](https://zimfw.sh/) and [Powerlevel10k](https://github.com/romkatv/powerlevel10k) |
| Shell tools | [tmux](https://github.com/tmux/tmux/wiki), [fzf](https://junegunn.github.io/fzf/), [zoxide](https://github.com/ajeetdsouza/zoxide) |
| Editors | [Neovim](https://neovim.io/), [Vim](https://www.vim.org/), [Zed](https://zed.dev/) |
| Browser | [qutebrowser](https://qutebrowser.org/) |
| PDF viewer | [Zathura](https://pwmt.org/projects/zathura/) |
| Music | [MPD](https://www.musicpd.org/), [ncmpcpp](https://rybczak.net/ncmpcpp/) |

## Local tests

Run `bash tests/post-install.sh` for offline installer tests and `bash tests/check-migration.sh` for a real chezmoi upgrade in a temporary home. Neither test installs packages. The package transactions in `tests/install-suite.sh` are intended for disposable CI containers.

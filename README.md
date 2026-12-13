# Dotfiles

## Usage

Tested on [Debian 13](https://www.debian.org/), [Fedora 44](https://fedoraproject.org/), [Ubuntu 24.04 LTS and Ubuntu 26.04 LTS](https://ubuntu.com/).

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

The setup script asks before applying the dotfiles with [chezmoi](https://www.chezmoi.io/).

## Configurations

| Category | Software |
| --- | --- |
| Desktop | [niri](https://niri-wm.github.io/niri/) with [Dux Modular Shell (DMS)](https://duxlabs.dev/docs/dms/overview) integration |
| Terminals | [foot](https://codeberg.org/dnkl/foot), [Ghostty](https://ghostty.org/) |
| Shells | [Bash](https://www.gnu.org/software/bash/), [Zsh](https://www.zsh.org/) with [Zimfw](https://zimfw.sh/) and [Powerlevel10k](https://github.com/romkatv/powerlevel10k) |
| Shell tools | [tmux](https://github.com/tmux/tmux/wiki), [fzf](https://junegunn.github.io/fzf/), [zoxide](https://github.com/ajeetdsouza/zoxide) |
| Editors | [Neovim](https://neovim.io/), [Vim](https://www.vim.org/), [Zed](https://zed.dev/) |
| Browser | [qutebrowser](https://qutebrowser.org/) |
| PDF viewer | [Zathura](https://pwmt.org/projects/zathura/) |
| Music | [MPD](https://www.musicpd.org/), [ncmpcpp](https://rybczak.net/ncmpcpp/) |

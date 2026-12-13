# Dotfiles

Interactive setup for Debian 13, Fedora 44, and Ubuntu 24.04 and 26.04 LTS. On Ubuntu, enable the Universe repository before installing.

## Quick start

Install [chezmoi](https://www.chezmoi.io/install/) and Git, then run these commands as your regular user. The script uses `sudo` for package installation.

```bash
chezmoi init https://github.com/fff-star/dotfiles.git
cd "$(chezmoi source-path)"
./post-install.sh
```

`chezmoi init` downloads the repo without applying the dotfiles. Skip the first command if you already manage this repo with chezmoi.

## Using the menu

1. Press **Enter** for the default setup (`1 4 5 6`), type a selection like `1 3 6`, or enter `all`.
2. Press **Enter** to skip applying the dotfiles, or type `y` to apply **all** of them after installation. Review them with `chezmoi diff` first, as they can replace existing settings.
3. Answer the follow-up questions, review the plan and type `y` at `Proceed?` to install.

| Group | Installs |
| --- | --- |
| 1 | Shell tools, Neovim and C/C++ tools |
| 2 | Rust and Cargo |
| 3 | Go |
| 4 | Wayland tools and niri if available |
| 5 | Fonts and optional 0xProto Nerd Font |
| 6 | Fcitx5, Rime and optional Rime Ice |
| 7 | XeLaTeX, Chinese TeX and Zathura (large download) |
| 8 | Music tools and directories |
| 9 | qutebrowser |

Use `./post-install.sh --dry-run` to preview without making changes, or enter `q` at any menu prompt to quit.

After applying the dotfiles, open Neovim to let Mason install language servers. Use `:Mason` to check progress.

After setting up Chinese input, log out and back in. Press **Ctrl+Space** to toggle Rime and **F4** to switch input schemes.

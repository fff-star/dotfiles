# Dotfiles

Interactive setup for Debian 13, Fedora 44, and Ubuntu 24.04 and 26.04 LTS. On Ubuntu, enable the Universe repository before installing.

## Quick start

With Git and curl installed, run **one** of these commands as your regular user to install [chezmoi](https://www.chezmoi.io/install/) in `~/.local/bin` and download the dotfiles.

**GitHub**

```bash
sh -c "$(curl -fsSL https://get.chezmoi.io)" -- -b "$HOME/.local/bin" init https://github.com/fff-star/dotfiles.git
```

**Codeberg**

```bash
sh -c "$(curl -fsSL https://get.chezmoi.io)" -- -b "$HOME/.local/bin" init https://codeberg.org/fff-star/dotfiles.git
```

By default, the menu asks before applying the dotfiles. To apply them immediately, replace `init` with `init --apply` and skip the apply prompt later.

Run the menu with the commands below. If you already manage this repo with chezmoi, start here. Package installation uses `sudo`.

```bash
export PATH="$HOME/.local/bin:$PATH"
cd "$(chezmoi source-path)" && ./post-install.sh
```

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

If installation stops, fix the error and rerun the same selection. Completed steps stay in place. The script backs up changed input settings, fonts and editor links under `$XDG_STATE_HOME/post-install` (default `~/.local/state/post-install`).

After applying the dotfiles, open Neovim to let Mason install language servers. Use `:Mason` to check progress.

After setting up Chinese input, log out and back in. Press **Ctrl+Space** to toggle Rime and **F4** to switch input schemes.

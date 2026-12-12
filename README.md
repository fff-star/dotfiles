# 🛠️ Dotfiles

Personal dotfiles for a minimal, keyboard-driven Wayland setup, managed by [chezmoi](https://www.chezmoi.io/).

## 🖥️ Core Stack

- **WM:** [niri](https://niri-wm.github.io/niri/index.html) — scrollable-tiling compositor
- **Shell:** Zsh ([Zimfw](https://github.com/zimfw/zimfw)) + [Bash](https://www.gnu.org/software/bash/) + [Powerlevel10k](https://github.com/romkatv/powerlevel10k)
- **Terminal:** [Ghostty](https://ghostty.org/) & [foot](https://codeberg.org/dnkl/foot)
- **Editors:** [Neovim](https://neovim.io/) (Lua config) & [Zed](https://zed.dev/)
- **Browser:** [qutebrowser](https://qutebrowser.org/)
- **Media:** [MPD](https://www.musicpd.org/) + [ncmpcpp](https://github.com/ncmpcpp/ncmpcpp)
- **PDF/LaTeX:** [Zathura](https://pwmt.org/projects/zathura/)
- **Multiplexer:** [tmux](https://github.com/tmux/tmux) ([catppuccin](https://github.com/catppuccin/tmux))

## 🚀 Quick Start

Bootstrap chezmoi and apply the configs, choosing whichever mirror you prefer:

**GitHub**

```bash
sh -c "$(curl -fsLS get.chezmoi.io)" -- init --apply https://github.com/fff-star/dotfiles.git
```

**Codeberg**

```bash
sh -c "$(curl -fsLS get.chezmoi.io)" -- init --apply https://codeberg.org/fff-star/dotfiles.git
```

> [!CAUTION]
> `--apply` overwrites existing files in your `$HOME`. Back up first!

> [!NOTE]
> These are personal configs — a few files contain machine-specific absolute paths (e.g. `/home/fff`).
> If your username differs, run `chezmoi init` **without** `--apply`, review or convert the affected files to chezmoi templates, then run `chezmoi apply`.

## Interactive installation on Debian and Fedora

Run this in the checkout as your normal desktop user. The installer asks for
`sudo` only for package management. If you already ran `chezmoi init`, use

```bash
cd "$(chezmoi source-path)"
./post-install.sh
```

With a plain Git checkout, run `./post-install.sh` from its root. Use
`./post-install.sh --dry-run` for the same menu without network or disk changes.
The final confirmation defaults to **No**. Enter `q` to quit.

| Input | Selection |
| --- | --- |
| Enter | Default groups `1 4 5 6` |
| `1` | Shell tools, Neovim, GCC, Clang, CMake, Ninja and GDB |
| `2` | Rust and Cargo |
| `3` | Go |
| `4` | Wayland utilities |
| `5` | Fonts |
| `6` | Fcitx5 and Rime |
| `7` | TeX and Zathura |
| `8` | Music tools |
| `9` | qutebrowser |
| `all` | Groups 1–9, including the large TeX installation |

Combine groups with spaces or commas, e.g. `1 3 6`. After you choose groups,
the installer asks whether to apply this checkout with chezmoi. Press Enter
to skip, even with `all`. Choosing yes requires an installed `chezmoi` and
can overwrite files after prompting for existing changes.

Group 1 requires Neovim 0.12.0+ and Tree-sitter CLI 0.26.1+. Fedora uses
the distro packages. On Debian x86-64 and ARM64, the installer downloads
the latest stable binaries from the official GitHub releases, verifies their
SHA-256 digests and checks both versions before updating the links in
`~/.local/bin`. It keeps older releases in `~/.local/opt/post-install`
and backs up replaced commands under `~/.local/state/post-install`.
Local installs query GitHub anonymously by default. If rate-limited, you
can supply `POST_INSTALL_GITHUB_TOKEN` in the environment. CI uses its
read-only token for these two API requests only.
Open a new shell or run `export PATH="$HOME/.local/bin:$PATH"`.
Rust is optional. Zimfw and lazy.nvim bootstrap on first launch after
applying the dotfiles.

Only enabled package repositories are used. Availability of niri, Ghostty,
DMS, xwayland-satellite, Debian eza and Fedora MPD varies. Missing optional
packages produce a warning. The music group creates the directories used by
the MPD and ncmpcpp configs. It does not enable a user service. The fonts
group offers a separate [0xProto Nerd Font](https://github.com/ryanoasis/nerd-fonts)
download for foot and Ghostty.

### Chinese input

Select `6`, then accept the defaults for [Rime Ice](https://github.com/iDvel/rime-ice)
and niri/GNOME Wayland, or select X11. Declining Ice uses the distro schemas.
The installer keeps IBus installed. It configures the US keyboard and Rime,
GTK/Qt frontends, CJK fonts, `environment.d/fcitx5.conf` and login startup
via Debian's `im-config` or Fedora's XDG autostart. The Wayland preset follows
this niri setup. KDE Plasma's virtual keyboard setup is separate.

Log out and back in. Press **Ctrl+Space** to toggle Rime and **F4** to switch
between Rime Ice, simplified Pinyin, Luna Pinyin and Microsoft double Pinyin.
The first dictionary build may take a few minutes. If an old schema remains
active, select the desired one with F4 or redeploy Rime from the Fcitx5 menu.

To refresh Ice, select `6` again. The script downloads the upstream dictionaries,
schemas, Lua and OpenCC files before copying them into
`~/.local/share/fcitx5/rime`. It replaces `default.custom.yaml` and the Fcitx5
profile. Learned words (`*.userdb`), sync data and `custom_phrase.txt` stay
in place. Existing IBus learning data is not imported.

Before replacing a different input or font file, the installer prints a
backup directory under `~/.local/state/post-install/`. To restore a file,
copy it back from the corresponding `config/`, `data/` or `home/` subtree
to `~/.config/`, `~/.local/share/` or `~/`. Custom XDG paths are respected.
New files and installed packages have no previous version in this backup.
The backup does not cover changes made by `chezmoi apply`.

### Tests

Run `./tests/post-install.sh` for offline regression tests in a temporary
home. They require Bash, Git, jq, tar, gzip, zip and unzip. They cover every menu group,
optional packages, cancellation, backups, broken downloads and repeat runs.
Run `./tests/check-compilers.sh` to compile and execute C17 and C++20 with
GCC and Clang on a machine that already has the compilers.

The [Post-install workflow](.github/workflows/post-install.yml) uses the real
installer, repositories and downloads in Debian 13 and Fedora 44 containers.
Pushes and pull requests touching the installer, tests or managed configs
run four independent jobs per distro. **Run workflow** in GitHub Actions
instead selects `all` in a single transaction per distro to catch conflicts.

| Job | Groups | Checks after installation |
| --- | --- | --- |
| Default | 1, 4, 5, 6 | C/C++, CMake and Ninja, shell and editor tools, Wayland commands, font matching, Fcitx5 deployment and Rime Ice tables |
| Languages | 2, 3 | Build and run Rust and Go programs without fetching extra dependencies |
| Documents | 7 | Compile a Chinese PDF with latexmk and XeLaTeX, check Zathura’s Poppler plugin |
| Media | 8, 9 | Check music directories and clients, query a private MPD instance when available, check qutebrowser CLI and config syntax |

The workflow checks installed packages with dpkg or RPM. Missing optional
packages appear as skips in the job summary. The default and combined runs
also apply the checkout to a disposable home, validate foot and niri (when
available), bootstrap Zimfw and check its modules. They build and load a
test parser and check the lazy.nvim repositories, Tree-sitter parsers and
Mason server binaries. Mason uses `go install` for `gopls`, so Neovim requests
it only when Go is present. The combined run includes Go and checks `gopls`.
Incompatible editor versions fail the job.
CI leaves the login shell alone. It does not test graphical login, audio
playback, browser rendering or candidate window placement.

## 🔄 Updates

After the initial setup, pull changes from the repo and apply them with:

```bash
chezmoi update
```

## 📁 What's Managed

Shell (`.zshrc`, `.bashrc`, `.p10k.zsh`) · niri (incl. DMS) · Ghostty · foot · Neovim · Zed · qutebrowser · MPD/ncmpcpp · Zathura · tmux · misc user scripts

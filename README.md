# 🖥️ Personal macOS, Ubuntu & Windows Machine Setup

![CI](https://github.com/dombean/ansible/actions/workflows/ci.yml/badge.svg)
![Checks](https://github.com/dombean/ansible/actions/workflows/checks.yml/badge.svg)
![LazyVim Scripts](https://github.com/dombean/ansible/actions/workflows/lazyvim.yml/badge.svg)

This repository automates the setup of my personal machines, complete with my
preferred dotfiles. On macOS, a Homebrew script installs my tooling; on Ubuntu,
an Ansible playbook installs my tooling and configuration. It also includes
LazyVim (Neovim) installers for macOS, Ubuntu and Windows.

> This repository is tailored to my personal preferences and is not intended for
> general use. Some files are encrypted and some steps need access to my GitHub
> account, so those parts only work for me.

## 🧭 Where to Start

| Machine | Start here | What it uses |
|---|---|---|
| Mac | [Mac Setup](#-mac-setup) | Homebrew and GNU Stow |
| Ubuntu | [Ubuntu Setup](#-ubuntu-setup) | Ansible |
| Windows (Neovim only) | [Windows Setup](#-windows-setup) | winget |

Something not working? See [Troubleshooting](#-troubleshooting).

## 🍏 Mac Setup

**Before starting:** use an administrator account, and have the Ansible Vault
password to hand for step 3.

1. Install Apple's command line tools, which include `git`:

    ```bash
    xcode-select --install
    ```

   Wait for the installer window to finish, then clone this repository:

    ```bash
    git clone https://github.com/dombean/ansible.git ~/ansible
    cd ~/ansible
    ```

2. Install Homebrew and my apps. This takes a while (MacTeX alone is several
   gigabytes) and some apps ask for the Mac password:

    ```bash
    ./mac_scripts/setup_brew_mac.sh
    ```

   It skips the dotfiles for now, because they have not been cloned yet. Open a
   new terminal afterwards. If `brew` is not found, see
   [Troubleshooting](#-troubleshooting).

3. Generate an SSH key and add it to my GitHub account: follow
   [Running the SSH key script](#running-the-ssh-key-script). Step 2 installed
   Ansible, which decrypts that script.

4. Clone my dotfiles and link them. The installer uses GNU Stow, picks the right
   packages for macOS and never overwrites an existing file:

    ```bash
    git clone git@github.com:dombean/dotfiles.git ~/dotfiles
    ~/dotfiles/install.sh
    ```

   Re-running `setup_brew_mac.sh` does the same, but also upgrades every Homebrew
   package. It looks in `~/dotfiles` unless `DOTFILES_DIR` is set:

    ```bash
    DOTFILES_DIR=/path/to/dotfiles ./mac_scripts/setup_brew_mac.sh
    ```

5. Set up Neovim. It is no longer managed via Stow, so use the installer
   described in [LazyVim Setup](#-lazyvim-setup-neovim):

    ```bash
    cd ~/ansible
    ./lazyvim/install_lazyvim_mac.sh
    ```

6. Install the apps Homebrew doesn't have, from their own sites:

    - [Aliento](https://inchman.gumroad.com/l/Aliento)
    - [Exodus](https://www.exodus.com/download/): a crypto wallet, so only ever
      download it from there
    - [pCloud Drive](https://www.pcloud.com/how-to-install-pcloud-drive-mac-os.html)

7. Optional: copy the app that opens the Yazi file manager in Ghostty. It relies
   on the `y` shell command being available in zsh:

    ```bash
    cp -R ~/ansible/mac_scripts/open_yazi.app /Applications/
    ```

### 🔍 Keeping the App List Up to Date

Run this now and then to compare the Mac with `setup_brew_mac.sh`:

```bash
./mac_scripts/check_brew.sh
```

It lists packages that Homebrew has renamed or retired, apps installed on the Mac
but missing from the script, and the other way round. It never changes anything.

### ⌨️ Keyboard Configuration

**Switch keyboard layout to US (if using a US keyboard)**

Use **US**, not **US International**. US International treats quote and apostrophe keys
as dead keys (they underline and wait for a follow-up keystroke), which breaks normal typing.

1. Go to **System Settings → Keyboard → Input Sources**
2. Click **+**, search for **English**, and select **US**
3. Click **Add**, then remove any other layouts (e.g. British, US International) using **−**

**Fix Vim key-repeat (disable press-and-hold accent picker)**

macOS intercepts held keys to show a diacritic popup, which breaks
held `j`/`k` navigation in Vim. Disable it with:

```bash
defaults write NSGlobalDomain ApplePressAndHoldEnabled -bool false
```

Restart VSCode after running. To revert:

```bash
defaults delete NSGlobalDomain ApplePressAndHoldEnabled
```

**Key repeat speed**

In **System Settings → Keyboard**, set:
- **Key Repeat Rate** → Fast
- **Delay Until Repeat** → Short

### 📄 LaTeX & VimTeX

VimTeX (in Neovim) compiles with `latexmk`, which ships with MacTeX/TeX Live but
often isn't on the shell `PATH`. First locate it:

```bash
# Most reliable -- searches all the usual TeX locations
find /Library/TeX /usr/local/texlive /usr/local/bin /opt/homebrew -name "latexmk" 2>/dev/null

# Quick check if it's already on your shell PATH
which latexmk

# If `which` comes up empty, check if the TeX bin dir exists at all
ls /Library/TeX/texbin/ 2>/dev/null | head -5
```

Symlinking the TeX bin into `/usr/local/bin` is the cleanest fix -- it also makes
`pdflatex`, `bibtex`, etc. work in Neovim without any further config. Bulk-symlink
the whole TeX bin (adjust the year/arch to match your install):

```bash
sudo ln -s /usr/local/texlive/2026/bin/universal-darwin/* /usr/local/bin/
```

## 🐧 Ubuntu Setup

**Before starting:** use an account with `sudo` rights, and have the Ansible
Vault password to hand.

1. Clone this repository to the location `setup.sh` expects, then run it:

    ```bash
    sudo apt-get update && sudo apt-get install --yes git
    git clone https://github.com/dombean/ansible.git ~/ansible_ubuntu_install
    cd ~/ansible_ubuntu_install
    ./setup.sh
    ```

   `setup.sh` installs Ansible and runs the playbook (`main.yml`), asking for the
   `sudo` password and then the vault password. The playbook installs my apps,
   removes some default Ubuntu ones, switches the shell to zsh, and clones and
   links my dotfiles. Extra arguments are passed on to `ansible-playbook`.

   To run only one part, use its tag, for example `./setup.sh --tags apps`:

    | Tag | What it installs |
    |---|---|
    | `core` | Everyday apps, i3, zsh, lazygit, Ghostty, fonts and locking on suspend |
    | `latex` | LaTeX (over 600 MB to download) |
    | `tools` | My dotfiles, Miniconda, Rust, Yazi and fd |
    | `apps` | Brave, VS Code, Claude, ChatGPT and the other apps below |

2. Log out and back in so the shell change takes effect.

3. Generate an SSH key and add it to my GitHub account: see
   [Running the SSH key script](#running-the-ssh-key-script).

4. Download the Bitwarden CLI into `~/Applications`. The script then says how to
   add pCloud, which has to be downloaded by hand:

    ```bash
    ./download_appimages.sh
    ```

5. Set up Neovim with the installer described in
   [LazyVim Setup](#-lazyvim-setup-neovim):

    ```bash
    ./lazyvim/install_lazyvim_ubuntu.sh
    ```

6. Change the GTK theme to `Arc-Dark` using `gnome-tweaks`.

### 📦 Apps and Updates

The `apps` part installs the apps listed in `vars/apps.yml` from official sources.
One failing doesn't stop the others, and the run ends by listing any that failed.

| Apps | How they update |
|---|---|
| Brave, VS Code, Claude Desktop, Claude Code, ChatGPT, Spotify, Sound Switcher, Proton VPN | With the rest of Ubuntu (`apt upgrade`) |
| Bitwarden, Standard Notes, VeraCrypt | Re-run the playbook: `./setup.sh --tags apps` |

These used to come from `deb-get`, which the playbook no longer needs. If
`dpkg -S "$(command -v deb-get)"` names a package, remove it with
`sudo apt purge deb-get`; otherwise delete the file it finds.

## 🪟 Windows Setup

Only Neovim is set up on Windows.

**Before starting:** `winget` must be available (it comes with **App Installer**
from the Microsoft Store). Neovim's terminal is configured to use PowerShell 7,
which the script does not install, so install it along with Git:

```powershell
winget install --id Microsoft.PowerShell --exact
winget install --id Git.Git --exact
```

Then, in a new PowerShell window:

```powershell
git clone https://github.com/dombean/ansible.git
cd ansible
# If scripts are blocked, allow for the current session first:
Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass
./lazyvim/install_lazyvim_windows.ps1
```

The script also works when downloaded on its own: it then fetches the plugin
files it needs from GitHub.

## ⚡ LazyVim Setup (Neovim)

The `lazyvim/` folder contains one-shot installers that set up
[LazyVim](https://www.lazyvim.org/) along with my personal customisations on a
fresh machine. Pick the script for my platform:

| Platform | Script | Package manager |
|---|---|---|
| macOS | `lazyvim/install_lazyvim_mac.sh` | Homebrew |
| Ubuntu | `lazyvim/install_lazyvim_ubuntu.sh` | apt-get |
| Windows | `lazyvim/install_lazyvim_windows.ps1` | winget |

**What each script does:**

1. Installs Neovim and LazyVim's recommended dependencies (`git`, `ripgrep`,
   `fd`, `fzf`, `lazygit`, a C compiler, and a Nerd Font). On Ubuntu, Neovim,
   `lazygit` and the Nerd Font come from their official releases, as apt's Neovim
   is usually too old; and `fd` is exposed as a shim for apt's `fdfind`. On
   Windows it also installs Node.js, which Mason needs for many LSP servers.
   Re-running the Ubuntu script updates Neovim, but also starts a fresh config
   (see the next step).
2. Backs up any existing Neovim config/state (timestamped `.bak.<date>`), so
   re-running never clobbers an existing setup.
3. Clones the [LazyVim starter](https://github.com/LazyVim/starter) into the
   config dir (`~/.config/nvim` on macOS/Ubuntu, `%LOCALAPPDATA%\nvim` on
   Windows) and strips its `.git`.
4. Copies my custom plugin specs from `lazyvim/nvim/lua/plugins/` into the
   config.
5. Appends my auto-centring cursor keymaps (`lazyvim/keymaps-snippet.lua`) to
   `lua/config/keymaps.lua`, guarded by a marker comment so re-runs don't
   duplicate them.
6. **(Windows only)** Writes `lua/config/options.lua` so Neovim's built-in
   terminal uses PowerShell 7 (`pwsh`) instead of the legacy `cmd.exe`/Windows
   PowerShell, guarded by the same marker-comment pattern so re-runs don't
   duplicate it.

**My customisations** (see each file in `lazyvim/nvim/lua/plugins/`):

- **auto-save.nvim** -- saves on leaving Insert mode / text change (1s debounce).
- **noice.nvim** -- disabled.
- **hardtime.nvim** -- enforces better Vim motion habits.
- **nvim-surround** -- add/change/delete surrounding brackets, quotes, tags.
- **Auto-centring keymaps** -- `zz` after `<C-d>`/`<C-u>`, `n`/`N`, `G`, `*`/`#`.
- **flash.nvim** -- built into LazyVim, no install needed (`s` to jump).
- **snacks.nvim projects picker** -- points the projects picker at my dev
  folders. The path is resolved at runtime (no hardcoded absolute path): set
  the `NVIM_DEV_DIR` environment variable to override it, otherwise it defaults
  to `~/Downloads/Repos` on Windows, or `~/Documents/dev/repos` and
  `~/Documents/repos` elsewhere. Missing directories are ignored. Note: match
  the directory's real casing -- the picker dedupes by exact path string, so on
  Windows (case-insensitive lookups) a casing mismatch with the `recent` source
  makes a repo show up twice.

### Running it

Run these from the root of this repository.

**macOS:**

```bash
./lazyvim/install_lazyvim_mac.sh
```

**Ubuntu:**

```bash
./lazyvim/install_lazyvim_ubuntu.sh
```

**Windows (PowerShell)** -- see [Windows Setup](#-windows-setup) for prerequisites:

```powershell
# If scripts are blocked, allow for the current session first:
Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass
./lazyvim/install_lazyvim_windows.ps1
```

After running: launch `nvim`, let plugins install, then run `:Lazy sync`. Set
the terminal font to a Nerd Font so icons render.

### Testing

The `.github/workflows/lazyvim.yml` workflow tests all three installers whenever
files under `lazyvim/` change (and on manual dispatch):

- **Lint** -- `shellcheck` on the macOS/Ubuntu scripts and `PSScriptAnalyzer` on
  the Windows script (runs on Linux, fast).
- **Smoke test** -- actually runs each installer on macOS, Ubuntu, and Windows
  runners, performs a headless `:Lazy sync`, and verifies the custom plugins were
  cloned and the keymaps applied (the Windows run additionally checks that the
  PowerShell 7 shell options were written to `options.lua`).

## 🔐 Encrypted Files (Ansible Vault)

`secrets.yml` and `generate_ssh_github.sh` are encrypted with Ansible Vault.
This repository is public, so never commit a decrypted copy. On its own,
`ansible-vault decrypt <file>` replaces the encrypted file with plain text in
place. Use `--output` to write the decrypted copy outside the repository instead.

### Running the SSH key script

`generate_ssh_github.sh` cannot be run until it is decrypted. From the root of
this repository:

```bash
ansible-vault decrypt --output ~/generate_ssh_github.sh generate_ssh_github.sh
chmod u+x ~/generate_ssh_github.sh
~/generate_ssh_github.sh
rm ~/generate_ssh_github.sh
```

You will be prompted for the vault password.

### Viewing or editing an encrypted file

```bash
ansible-vault view secrets.yml
ansible-vault edit secrets.yml
```

## 🩹 Troubleshooting

| Problem | What to do |
|---|---|
| `brew: command not found` after installing on a Mac | Run `eval "$(/opt/homebrew/bin/brew shellenv)"` (Apple Silicon) or `eval "$(/usr/local/bin/brew shellenv)"` (Intel). Add the same line to `~/.zprofile` to make it permanent. |
| One app failed in `setup_brew_mac.sh` | The script carries on after a failure. Scroll up for the error, then run that one `brew install` line again. |
| `stow` reports a conflict with an existing file | Stow will not overwrite real files. Move the file it names out of the way (for example `mv ~/.zshrc ~/.zshrc.bak`), then run the command again. |
| `$ANSIBLE_VAULT...: command not found` | The script is still encrypted: see [Running the SSH key script](#running-the-ssh-key-script). |
| `Attempting to decrypt but no vault secrets found` | Add `--ask-vault-pass` to the `ansible-playbook` command. |
| The playbook ends with "Stop if any failure needs fixing" | Everything else was installed. The message names each app that failed and why. If Spotify reports `NO_PUBKEY` or `EXPKEYSIG`, its signing key has changed: see the note in `vars/apps.yml`. |
| Icons missing in Neovim or Yazi | Set the terminal font to a Nerd Font. |
| `latexmk` not found | See the LaTeX & VimTeX notes under [Mac Setup](#-mac-setup). |

## 🐳 Local Testing with Docker

I can test the Ansible playbook locally using Docker. This allows me to ensure that
my playbook is working correctly before deploying it to my Ubuntu machine.

### 🏗️ Building the Docker Image

Build the Docker image with the following command:

```bash
docker build -t ansible-build -f Dockerfile .
```

If I need to build the image without using cache, I can use the `--no-cache` flag:

```bash
docker build -t ansible-build -f Dockerfile . --no-cache
```

### 🏃 Running the Docker Container

The image has an `ENTRYPOINT` of `entrypoint.sh`, so running it directly runs
the Ansible playbook (prompting for the vault password since `VAULT_PASS` isn't
set locally):

```bash
docker run -it ansible-build               # everything
docker run -it ansible-build --tags apps   # one part
```

To instead drop into a shell and explore the container -- e.g. to verify that
the playbook applied correctly -- override the entrypoint:

```bash
docker run -it --entrypoint bash ansible-build
```

## 🤖 Continuous Integration (CI)

The `.github/workflows/ci.yml` workflow is the CI gate for the Ansible setup.
It runs the same Docker-based test as above, but automatically in GitHub
Actions, so a broken playbook is caught before it ever reaches a real machine.

**When it runs:**

| Trigger | What runs |
|---|---|
| A push to `main` that changes the playbook or the Docker image | Each tag (`core`, `latex`, `tools`, `apps`) as its own job, all at the same time |
| Every Monday, or started by hand from the **Actions** tab | The whole playbook in one go |

Separate jobs are quicker and show which part broke. The weekly run catches parts
that only clash together, and changes made by the projects the playbook installs.
A newer push cancels the run of the previous one. GitHub pauses the weekly run
after 60 days without any activity in the repository.

**What each job does:** builds the Docker image, then runs the playbook in it. The
`VAULT_PASS` secret is passed in only at that point, so it is never stored in the
image. The log ends with the slowest tasks.

**What it can't check:** Proton VPN needs systemd, which containers don't run, so CI
only checks that it could be installed.

> The `VAULT_PASS` secret must be configured in the repository's
> **Settings → Secrets and variables → Actions** for the build to succeed.

### ✅ Checks

`check.sh` checks this repository without needing the vault password:

| Command | What it does | Needs |
|---|---|---|
| `./check.sh` | Lints the scripts, checks the playbook's syntax, that CI runs every task, that the README's links work, and that nothing private is in the files or the history | `shellcheck`, `ansible` |
| `./check.sh staged` | Checks what is about to be committed for anything private | `git` |
| `./check.sh history` | Checks every commit for anything private | `git` |
| `./check.sh packages` | Checks that every Ubuntu package still exists in both supported Ubuntu versions | `ansible`, Docker |
| `./check.sh run apps` | Runs one part of the playbook twice in a new container, without my dotfiles | Docker |

The `.github/workflows/checks.yml` workflow runs `./check.sh` and `./check.sh packages`
on every push and pull request, and every Monday.

**Privacy checks:** this repository is public, so the checks look for tokens, private
keys, email addresses, home folder paths and decrypted vault files, and for commits
made with an email other than GitHub's no-reply address. They print only where they
found something, never what it was. The hooks in `.githooks` run them before each
commit and push, so nothing private reaches GitHub. Turn them on once in each clone:

```bash
git config core.hooksPath .githooks
```

### 🤖 Dependabot

`.github/dependabot.yml` enables weekly Dependabot updates for the
`github-actions` ecosystem, so the action versions used across these workflows
(e.g. `actions/checkout`) stay current automatically.

## 🗂️ Repository Structure

- `entrypoint.sh`: Script that serves as the starting point for the Docker container.
- `generate_ssh_github.sh`: Script to generate an SSH key and add it to GitHub (encrypted with Ansible Vault).
- `setup.sh`: Bash script to install Ansible on Ubuntu, clone this repository and run the playbook.
- `download_appimages.sh`: Script to download the Bitwarden CLI on Ubuntu, with steps for adding pCloud.
- `check.sh`: Checks this repository; run it before committing.
- `.githooks/`: Git hooks that run the privacy checks before each commit and push.
- `main.yml`: Main Ansible playbook that automates the setup of the Ubuntu machine.
- `tasks/`: Ansible task files used by `main.yml` (core setup, fonts, LaTeX, Miniconda, desktop, dotfiles, Rust tools, apps).
- `vars/apps.yml`: The apps to install, with their official sources.
- `README.md`: Documentation for the repository.
- `Dockerfile`: Dockerfile for building a Docker image of the setup (used locally and by CI).
- `secrets.yml`: Encrypted file containing sensitive information, managed with Ansible Vault.
- `mac_scripts/`: Folder containing scripts for macOS.
- `mac_scripts/setup_brew_mac.sh`: Bash script to set up Homebrew, install my tools and link my dotfiles on macOS.
- `mac_scripts/check_brew.sh`: Compares what's installed on the Mac with `setup_brew_mac.sh`.
- `mac_scripts/open_yazi.app`: Small macOS app that opens the Yazi file manager in Ghostty.
- `lazyvim/`: Folder with LazyVim installers and shared Neovim config.
- `lazyvim/install_lazyvim_mac.sh`: Installs Neovim + LazyVim + customisations on macOS via Homebrew.
- `lazyvim/install_lazyvim_ubuntu.sh`: Installs Neovim + LazyVim + customisations on Ubuntu via apt-get.
- `lazyvim/install_lazyvim_windows.ps1`: Installs Neovim + LazyVim + customisations on Windows via winget.
- `lazyvim/nvim/lua/plugins/`: Custom LazyVim plugin specs copied into the Neovim config.
- `lazyvim/keymaps-snippet.lua`: Auto-centring cursor keymaps appended to `keymaps.lua`.
- `.github/workflows/ci.yml`: CI that builds the Docker image and runs the Ansible playbook in it.
- `.github/workflows/checks.yml`: CI that runs `check.sh`.
- `.github/workflows/lazyvim.yml`: CI that lints and smoke-tests the LazyVim installers.
- `.github/dependabot.yml`: Weekly Dependabot updates for GitHub Actions versions.

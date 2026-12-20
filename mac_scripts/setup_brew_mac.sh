#!/bin/bash
#
# setup_brew_mac.sh
#
# Installs Homebrew (if missing) and my CLI tools, fonts and GUI apps, then
# links my dotfiles with GNU Stow if they have already been cloned. A package
# that fails to install does not stop the script, so check the output for errors.
#
# The dotfiles are expected in ~/dotfiles. To use another location:
#   DOTFILES_DIR=/path/to/dotfiles ./mac_scripts/setup_brew_mac.sh

DOTFILES_DIR="${DOTFILES_DIR:-$HOME/dotfiles}"

# Install Homebrew (if not installed)
if ! command -v brew >/dev/null 2>&1; then
  # Already installed but not on PATH? (Apple Silicon vs Intel paths)
  if [ ! -x /opt/homebrew/bin/brew ] && [ ! -x /usr/local/bin/brew ]; then
    /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
  fi
  # Make brew available in this session
  if [ -x /opt/homebrew/bin/brew ]; then
    eval "$(/opt/homebrew/bin/brew shellenv)"
  elif [ -x /usr/local/bin/brew ]; then
    eval "$(/usr/local/bin/brew shellenv)"
  else
    echo "Homebrew is not available, so nothing can be installed. See https://brew.sh" >&2
    exit 1
  fi
fi

# Install essential tools and utilities with Homebrew

# Update and upgrade Homebrew
brew update && brew upgrade

# Install CLI tools
brew install git                                  # Version control system
brew install lazygit                              # Terminal UI for git
brew install bitwarden-cli                        # Command-line tool for Bitwarden password manager
brew install neovim                               # Modern Vim-based text editor
brew install eza                                  # Enhanced ls command
brew install bat                                  # A cat clone with syntax highlighting and Git integration
brew install glow                                 # Markdown renderer for the terminal
brew install mpv                                  # Command-line media player
brew install coreutils                            # GNU core utilities for macOS
brew install wget                                 # Network downloader
brew install yazi                                 # Terminal file manager
brew install ffmpeg                               # Multimedia framework for video and audio processing
brew install sevenzip                             # 7zip archiver
brew install jq                                   # Command-line JSON processor
brew install poppler                              # PDF utilities
brew install ocrmypdf                             # Makes scanned PDFs searchable (OCR)
brew install fd                                   # Faster alternative to find
brew install ripgrep                              # Fast search tool
brew install fzf                                  # Command-line fuzzy finder
brew install zoxide                               # Smart directory jumper
brew install imagemagick                          # Image manipulation tool
brew install font-symbols-only-nerd-font          # Symbol font for terminal
brew install --cask font-sauce-code-pro-nerd-font # Nerd font for coding
brew install --cask font-arimo                    # Arimo font
brew install --cask font-fira-code                # Fira Code font
brew install --cask font-fira-code-nerd-font      # Fira Code with icons
brew install --cask font-hack-nerd-font           # Hack with icons
brew install stow                                 # GNU Stow for managing dotfiles
brew install openjdk                              # OpenJDK Java Development Kit
brew install awscli                               # AWS Command Line Interface
brew install mac-mouse-fix                        # Mouse Tool for macOS for better mouse behaviour
brew install ouch                                 # Multi-Format Archive Tool
brew install ansible                              # Automation tool (also decrypts this repo's vault files)
brew install uv                                   # Fast Python package and project manager
brew install pipx                                 # Runs Python command-line tools in their own environments
brew install poetry                               # Python packaging and dependency manager
brew install shellcheck                           # Linter for shell scripts
brew install shfmt                                # Formatter for shell scripts
brew install git-filter-repo                      # Rewrites git history
brew install vhs                                  # Records terminal sessions as GIFs or videos
brew install aspell                               # Command-line spell checker
brew install exiftool                             # Reads and edits file metadata

# Install GPG and pinentry
brew install pinentry-mac gpg2 gnupg # For secure encryption and signing
brew install --cask gpg-suite        # GUI tools for GPG management

# Install GUI apps with Homebrew Cask
brew install --cask alt-tab                   # Window manager to switch between apps
brew install --cask hiddenbar                 # Menu bar organization
brew install --cask devtoys                   # Developer toolbox
brew install --cask miniconda                 # Python environment manager
brew install --cask veracrypt-fuse-t          # Disk encryption tool (needs no kernel extension)
brew install --cask betterdisplay             # Display management tool
brew install --cask display-pilot             # BenQ Display Pilot 2 monitor controls
brew install --cask latest                    # App update checker
brew install --cask ghostty                   # Terminal emulator
brew install --cask vlc                       # Media player
brew install --cask visual-studio-code        # Code editor
brew install --cask mactex                    # LaTeX distribution (TeX Live)
brew install --cask whatsapp                  # Messaging application
brew install --cask proton-mail               # Proton Mail app
brew install --cask blankie                   # Ambient sound mixer
brew install --cask pika                      # Colour picker
brew install --cask helium-browser            # Chromium-based web browser
brew install --cask brave-browser             # Brave web browser
brew install --cask raycast                   # Productivity launcher
brew install --cask spotify                   # Music streaming application
# Using Rift for now instead of AeroSpace (don't run both)
# brew install --cask nikitabobko/tap/aerospace # Tiling window manager
brew install acsandmann/tap/rift              # Tiling window manager
brew install --cask protonvpn                 # VPN client
brew install --cask flux-app                  # Flux screen color temperature app
brew install --cask proton-drive              # Proton Drive app
brew install --cask displaylink               # DisplayLink app for external displays
brew install --cask orbstack                  # OrbStack for containers and Linux on macOS
brew install --cask standard-notes            # Standard Notes app
brew install --cask plex                      # Plex media server app
brew install --cask keka                      # File archiver for macOS
brew install --cask mole-app                  # Disk cleaner and app optimiser
brew install --cask claude                    # Claude AI desktop app
brew install --cask chatgpt                   # ChatGPT desktop app
brew install --cask discord                   # Voice and text chat
brew install --cask zoom                      # Video calls
brew install --cask microsoft-teams           # Chat and video calls
brew install --cask microsoft-office          # Word, Excel, PowerPoint and Outlook
brew install --cask localsend                 # Shares files with nearby devices
brew install --cask transmission              # BitTorrent client
brew install --cask shottr                    # Screenshot tool
brew install --cask gcloud-cli                # Google Cloud command-line tools
brew install --cask radix                     # Disk space analyser

# Link my dotfiles (Neovim is set up by lazyvim/install_lazyvim_mac.sh)
if [ -x "$DOTFILES_DIR/install.sh" ]; then
  "$DOTFILES_DIR/install.sh"
else
  echo "No dotfiles found in $DOTFILES_DIR, so skipping them. See 'Mac Setup' in README.md."
fi

# Clean up outdated versions
brew cleanup

echo "Setup finished. Check the output above for any errors, then restart your terminal for changes to take effect."

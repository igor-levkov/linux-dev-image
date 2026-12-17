#!/usr/bin/env bash
# 02 | Personal development environment
# Run in Kitty inside GNOME after 01 and the reboot. Installs development
# tools, Podman, work apps and the shell prompt. Copies missing dotfiles and
# applies GNOME preferences for the current user, including shortcuts and the dock.
# Sign in to GitHub and VS Code Settings Sync manually afterwards.
set -euo pipefail

dry_run=false
if [[ ${1:-} == --dry-run ]]; then dry_run=true; shift; fi
(( $# == 0 )) || { echo "Usage: $0 [--dry-run]" >&2; exit 1; }
if ! $dry_run && [[ $EUID == 0 || $(rpm -E %fedora) != 45 || $(uname -m) != x86_64 ]]; then
    echo "Run as a regular user on Fedora 45 x86_64." >&2
    exit 1
fi

run() {
    if $dry_run; then printf '%q ' "$@"; echo; else "$@"; fi
}

if ! $dry_run && [[ -z ${DBUS_SESSION_BUS_ADDRESS:-} || ${XDG_CURRENT_DESKTOP:-} != *GNOME* ]]; then
    echo "Run this step from your GNOME session after ./01-fedora-install.sh." >&2
    exit 1
fi

if ! $dry_run && [[ ! -d /sys/module/nvidia_drm ]]; then
    echo "Warning: nvidia_drm is not loaded. Check NVIDIA and Secure Boot in README.md." >&2
fi

repo=$(cd -- "$(dirname -- "$0")" && pwd)
# DNF splits gpgkey on whitespace, so keep its temporary path free of spaces.
tmp=/tmp/linux-dev-image.XXXXXXXX
if ! $dry_run; then
    tmp=$(mktemp -d "$tmp")
    trap 'rm -rf -- "$tmp"' EXIT
fi

# Development tools and shell utilities
run sudo dnf5 install -y \
    git gh awscli2 podman yq ripgrep ShellCheck \
    bash-completion btop fastfetch fzf tldr \
    7zip tar unzip wget2-wget nss-tools bind-utils bluez-tools traceroute

# Fedora's colored Bash prompt. Enable this if you stop using Starship.
# run sudo dnf5 install -y bash-color-prompt

# VS Code settings and extensions are restored with Settings Sync.
if $dry_run || [[ ! -f /etc/yum.repos.d/vscode.repo ]]; then
    run sudo dnf5 config-manager addrepo --id=code --save-filename=vscode.repo \
        --set='name=Visual Studio Code' --set=baseurl=https://packages.microsoft.com/yumrepos/vscode \
        --set=gpgcheck=1 --set=gpgkey=https://packages.microsoft.com/keys/microsoft.asc
fi
run sudo dnf5 install code

# Chrome Stable configures google-chrome.repo for future DNF updates.
if $dry_run || ! rpm -q --quiet google-chrome-stable; then
    run sudo dnf5 \
        --repofrompath=chrome-install,https://dl.google.com/linux/chrome/rpm/stable/x86_64 \
        --setopt=chrome-install.gpgkey=https://dl.google.com/linux/linux_signing_key.pub \
        --setopt=chrome-install.gpgcheck=1 --setopt=chrome-install.includepkgs=google-chrome-stable \
        install --from-repo=chrome-install google-chrome-stable
fi

# The ChatGPT RPM installs its own repository and key for subsequent updates.
if $dry_run || ! rpm -q --quiet chatgpt; then
    run cp -- "$repo/keys/chatgpt.asc" "$tmp/chatgpt.asc"
    run sudo dnf5 \
        --repofrompath=chatgpt-install,https://persistent.oaistatic.com/codex-app-prod/linux/rpm/x86_64 \
        --setopt="chatgpt-install.gpgkey=file://$tmp/chatgpt.asc" \
        --setopt=chatgpt-install.gpgcheck=1 --setopt=chatgpt-install.repo_gpgcheck=1 \
        --setopt=chatgpt-install.includepkgs=chatgpt \
        install --from-repo=chatgpt-install chatgpt
fi

# JGraph publishes individual RPMs. Update the version and SHA256 together.
drawio_version=32.8.8
drawio_sha256=576b58bc5c549d1dd8091f57d8659303d17e84aab321ffaf734cf894fe9b2d8e
drawio_url="https://github.com/jgraph/drawio-desktop/releases/download/v$drawio_version/drawio-x86_64-$drawio_version.rpm"
if $dry_run; then
    echo "Download, verify SHA256 and install $drawio_url if draw.io is missing"
elif ! rpm -q --quiet draw.io; then
    curl -fL --retry 3 -o "$tmp/drawio.rpm" "$drawio_url"
    echo "$drawio_sha256  $tmp/drawio.rpm" | sha256sum --check
    sudo dnf5 install "$tmp/drawio.rpm"
fi

# Work apps from Flathub
run sudo flatpak remote-add --system --if-not-exists flathub https://flathub.org/repo/flathub.flatpakrepo
run sudo flatpak install --system -y --or-update flathub \
    com.synology.SynologyDrive me.iepure.devtoolbox

# Fedora's default Bash configuration includes ~/.local/bin.
if $dry_run; then
    echo "Download and verify Starship 1.28.0 for x86_64, install into ~/.local/bin"
elif [[ ! -x $HOME/.local/bin/starship ]] && ! command -v starship >/dev/null; then
    curl -fL --retry 3 -o "$tmp/starship.tar.gz" \
        https://github.com/starship/starship/releases/download/v1.28.0/starship-x86_64-unknown-linux-musl.tar.gz
    echo "fbb1a6b10f148b0cc7a174601430d0f29b80df2a115f2ab2cfc3b1c744df0e04  $tmp/starship.tar.gz" | sha256sum --check
    tar -xzf "$tmp/starship.tar.gz" -C "$tmp" starship
    install -Dm755 "$tmp/starship" "$HOME/.local/bin/starship"
fi

# Meslo Nerd Font for Kitty and Starship
font_dir="$HOME/.local/share/fonts/Meslo"
if $dry_run; then
    echo "Download and verify Meslo Nerd Font, install into $font_dir"
elif [[ ! -f $font_dir/MesloLGMNerdFont-Regular.ttf ]]; then
    curl -fL --retry 3 -o "$tmp/Meslo.zip" \
        https://github.com/ryanoasis/nerd-fonts/releases/download/v3.5.1/Meslo.zip
    echo "fb104893ecd8f57e8afacbc0a7086b42657120448d056d6093c728a9afb8e237  $tmp/Meslo.zip" | sha256sum --check
    mkdir -p "$font_dir"
    unzip -oq "$tmp/Meslo.zip" 'MesloLGMNerdFont-*.ttf' -d "$font_dir"
    fc-cache "$font_dir"
fi

# Fedora's stock ~/.bashrc sources ~/.bashrc.d/*. Keep any existing prompt setup.
configs=(.gitconfig .inputrc .config/starship.toml .config/kitty/{kitty,current-theme}.conf)
if $dry_run || ! grep -Fq 'starship init bash' "$HOME/.bashrc" 2>/dev/null; then
    configs+=(.bashrc.d/starship.sh)
fi
for file in "${configs[@]}"; do
    if ! $dry_run && [[ -e $HOME/$file || -L $HOME/$file ]]; then
        echo "Keeping existing $HOME/$file"
    else
        run install -Dm644 "$repo/$file" "$HOME/$file"
    fi
done

run mkdir -p "$HOME/Pictures/wallpapers"
run cp -n "$repo"/wallpapers/*.jpg "$HOME/Pictures/wallpapers/"

# Fedora creates the localized Projects folder at login.
paper=/usr/share/icons/Paper
sidebar="${XDG_DATA_HOME:-$HOME/.local/share}/icons/Paper/scalable/places/folder-projects-symbolic.svg"
bookmarks="${XDG_CONFIG_HOME:-$HOME/.config}/gtk-3.0/bookmarks"
if $dry_run; then
    echo "Use Paper flask icons for XDG Projects and place it below Documents in Nautilus"
    projects=
else
    projects=$(xdg-user-dir PROJECTS) || projects=
fi

if [[ -d $projects && ! $projects -ef $HOME ]]; then
    gio set "$projects" metadata::custom-icon "file://$paper/512x512/categories/applications-science.png"
    mkdir -p "${sidebar%/*}" "${bookmarks%/*}"
    if [[ ! -e $sidebar && ! -L $sidebar ]]; then
        ln -s "$paper/scalable/categories/applications-science-symbolic.svg" "$sidebar"
    fi

    # GTK bookmarks use escaped file URIs, including for localized names.
    folder_uri() { LC_ALL=C gio info -a '' "$1" | sed -n 's/^uri: //p'; }
    uri=$(folder_uri "$projects")
    docs=$(folder_uri "$(xdg-user-dir DOCUMENTS)") || docs=
    [[ -f $bookmarks ]] || touch "$bookmarks"
    awk -v p="$uri" -v d="$docs" '
        NR == FNR { if ($1 == p && !entry) entry = $0; next }
        $1 != p { print }
        d && $1 == d && !placed { print (entry ? entry : p); placed = 1 }
        END { if (!placed) print (entry ? entry : p) }
    ' "$bookmarks" "$bookmarks" > "$tmp/bookmarks"
    cmp -s "$bookmarks" "$tmp/bookmarks" || gio save "$bookmarks" < "$tmp/bookmarks"
fi

# Nautilus 51 offers an empty text file when the templates folder is empty.
run gsettings set org.gnome.nautilus.preferences default-folder-viewer list-view
run gsettings set org.gnome.nautilus.preferences show-create-link true
run gsettings set org.gnome.nautilus.compression default-compression-format encrypted_zip

# Keyboard layouts, mouse and desktop appearance
run gsettings set org.gnome.desktop.input-sources sources "[('xkb', 'us'), ('xkb', 'ru')]"
run gsettings set org.gnome.desktop.peripherals.mouse accel-profile flat
run gsettings set org.gnome.desktop.peripherals.mouse speed -0.82
run gsettings set org.gnome.desktop.interface icon-theme Paper
run gsettings set org.gnome.desktop.interface cursor-theme Paper
run gsettings set org.gnome.desktop.interface color-scheme prefer-dark
run gsettings set org.gnome.desktop.interface enable-hot-corners false
run gsettings set org.gnome.desktop.wm.preferences button-layout 'appmenu:minimize,maximize,close'
run gsettings set org.gnome.desktop.background picture-uri-dark "file://$HOME/Pictures/wallpapers/firewatch.jpg"
run gsettings set org.gnome.shell favorite-apps \
    "['org.gnome.Nautilus.desktop', 'org.mozilla.firefox.desktop', 'google-chrome.desktop', 'chatgpt.desktop', 'kitty.desktop', 'com.microsoft.VSCode.desktop']"

# Blank the screen after 10 minutes. Keep the computer awake on AC.
run gsettings set org.gnome.desktop.session idle-delay 600
run gsettings set org.gnome.settings-daemon.plugins.power sleep-inactive-ac-type nothing
run gsettings set org.gnome.settings-daemon.plugins.power power-button-action nothing

# Super+D shows the desktop, Super+B opens the browser, Super+T launches Kitty.
media_keys=org.gnome.settings-daemon.plugins.media-keys
run gsettings set org.gnome.desktop.wm.keybindings show-desktop "['<Super>d']"
run gsettings set "$media_keys" www "['<Super>b']"

# Set up Super+T only on a profile with no custom shortcuts.
if $dry_run || [[ $(gsettings get "$media_keys" custom-keybindings) == *'[]' ]]; then
    path=/org/gnome/settings-daemon/plugins/media-keys/custom-keybindings/custom0/
    shortcut="$media_keys.custom-keybinding:$path"
    run gsettings set "$shortcut" name Terminal
    run gsettings set "$shortcut" command kitty
    run gsettings set "$shortcut" binding '<Super>t'
    run gsettings set "$media_keys" custom-keybindings "['$path']"
fi

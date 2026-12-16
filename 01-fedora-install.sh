#!/usr/bin/env bash
# 01 | Fedora 45 Minimal to GNOME on this NVIDIA desktop
# Run from the console after installing the OS. Updates Fedora, adds GNOME,
# RPM Fusion, NVIDIA and video codecs, then enables graphical login.
# Check the NVIDIA signature and enroll the Secure Boot key per README.
# Continue with 02 inside GNOME after rebooting.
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

run sudo dnf5 upgrade --refresh -y

fedora_packages=(
    # GNOME, Wayland, audio and desktop integration
    gdm gnome-control-center gnome-initial-setup gnome-session-wayland-session
    gnome-shell gnome-software kitty nautilus
    pipewire-alsa pipewire-pulseaudio wireplumber
    flatpak xdg-desktop-portal-gnome xdg-desktop-portal-gtk xdg-user-dirs xdg-user-dirs-gtk
    gvfs-fuse gvfs-mtp gvfs-smb systemd-oomd-defaults tuned-ppd

    # Desktop apps, theme and fonts
    baobab celluloid file-roller firefox loupe papers sushi
    gnome-backgrounds gnome-calculator gnome-calendar gnome-clocks
    gnome-disk-utility gnome-system-monitor gnome-tweaks paper-icon-theme
    langpacks-en google-noto-color-emoji-fonts google-noto-sans-cjk-vf-fonts

    # RPM Fusion keys and Secure Boot tools
    distribution-gpg-keys akmods mokutil
)
run sudo dnf5 install -y "${fedora_packages[@]}"

# Prepare the signing key before akmod-nvidia starts its first build.
run sudo kmodgenca -a

# Use Fedora's copy of the RPM Fusion keys to verify both release packages.
for channel in free nonfree; do
    if $dry_run || ! rpm -q --quiet "rpmfusion-$channel-release"; then
        run sudo rpmkeys --import "/usr/share/distribution-gpg-keys/rpmfusion/RPM-GPG-KEY-rpmfusion-$channel-fedora-45"
        run sudo dnf5 --setopt=localpkg_gpgcheck=1 install -y \
            "https://mirrors.rpmfusion.org/$channel/fedora/rpmfusion-$channel-release-45.noarch.rpm"
    fi
done

# Freeworld complements Fedora's codecs. Leave the stock FFmpeg packages in place.
run sudo dnf5 install -y libavcodec-freeworld akmod-nvidia
run sudo systemctl enable gdm.service
run sudo systemctl set-default graphical.target

echo "Before rebooting, verify the NVIDIA signature and request MOK enrollment as described in README.md."
echo "After reboot, sign into GNOME and run ./02-fedora-image.sh."

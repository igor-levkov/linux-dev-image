#!/usr/bin/env bash
# 03 | Optional desktop applications
# Run after 02 to install or update communication, graphics and download tools
# plus Podman Desktop from Flathub. Skip this step if you only need the base setup.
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

run sudo flatpak install --system -y --or-update flathub \
    com.discordapp.Discord org.telegram.desktop \
    org.gimp.GIMP org.qbittorrent.qBittorrent io.podman_desktop.PodmanDesktop

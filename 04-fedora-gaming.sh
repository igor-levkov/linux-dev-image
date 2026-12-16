#!/usr/bin/env bash
# 04 | Optional games and Xbox controller support
# Run after 01 and 02 with the updated kernel running. Step 03 is optional.
# Unplug Xbox devices before starting. Installs Steam, RetroArch, Nestopia,
# steam-devices and the xone DKMS driver with wireless adapter firmware.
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

# RPM Fusion Free and Flathub were configured in 01 and 02.
run sudo dnf5 install -y steam-devices Nestopia git dkms kernel-devel-matched kernel-modules-extra make gcc bsdtar
run sudo flatpak install --system -y --or-update flathub \
    com.valvesoftware.Steam org.libretro.RetroArch

# xone replaces xpad. Its installer removes existing DKMS versions, so skip those.
if $dry_run; then
    echo "Install dlundqvist/xone v0.5.8 via DKMS if missing, then Xbox dongle firmware"
    exit 0
fi

driver=$(dkms status xone)
if [[ -n $driver && -f /lib/firmware/xone_dongle_02e6.bin && -f /lib/firmware/xone_dongle_02fe.bin &&
      -f /lib/firmware/xone_dongle_02f9.bin && -f /lib/firmware/xone_dongle_091e.bin ]]; then
    echo "Keeping existing xone driver and firmware."
    exit 0
fi

[[ -d /lib/modules/$(uname -r)/build ]] || { echo "Reboot into the updated kernel and rerun $0." >&2; exit 1; }
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
git clone --depth 1 --branch v0.5.8 https://github.com/dlundqvist/xone.git "$tmp/xone"
cd "$tmp/xone"
[[ $(git rev-parse HEAD) == f2aa9fe01103d7600553b505b298ff0bd47ff280 ]] || { echo "Unexpected xone revision." >&2; exit 1; }
if [[ -z $driver ]]; then
    sudo ./install.sh
fi
sudo ./install/firmware.sh

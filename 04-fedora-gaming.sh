#!/usr/bin/env bash
# 04 | Optional games and Xbox controller support
# Run after 01 and 02 with the updated kernel running. Step 03 is optional.
# Installs Steam, RetroArch, Nestopia and controller support. For the Xbox
# Wireless Adapter, unplug Xbox devices first and add --xone for DKMS and firmware.
set -euo pipefail

dry_run=false
xone=false
for arg in "$@"; do
    case $arg in
        --dry-run) dry_run=true ;;
        --xone) xone=true ;;
        *) echo "Usage: $0 [--dry-run] [--xone]" >&2; exit 1 ;;
    esac
done
if ! $dry_run && [[ $EUID == 0 || $(rpm -E %fedora) != 45 || $(uname -m) != x86_64 ]]; then
    echo "Run as a regular user on Fedora 45 x86_64." >&2
    exit 1
fi

run() {
    if $dry_run; then printf '%q ' "$@"; echo; else "$@"; fi
}

# RPM Fusion Free and Flathub were configured in 01 and 02.
run sudo dnf5 install -y steam-devices Nestopia kernel-modules-extra
run sudo flatpak install --system -y --or-update flathub \
    com.valvesoftware.Steam org.libretro.RetroArch

if ! $xone; then exit 0; fi
run sudo dnf5 install -y git dkms kernel-devel-matched make gcc bsdtar
if $dry_run; then
    echo "Check xone for the running kernel, install v0.5.8 if absent, then Xbox dongle firmware."
    exit 0
fi

kernel=$(uname -r)
check_xone() {
    if ! dkms status xone -k "$kernel" | grep -q ': installed$' ||
       ! modinfo -k "$kernel" xone_dongle >/dev/null; then
        echo "xone is not ready for $kernel. Check 'dkms status xone' and 'modinfo -k $kernel xone_dongle'." >&2
        exit 1
    fi
}

# Upstream removes other DKMS versions on install. Leave existing builds intact.
driver=$(dkms status xone)
if [[ -n $driver ]]; then
    check_xone
    if [[ -f /lib/firmware/xone_dongle_02e6.bin && -f /lib/firmware/xone_dongle_02fe.bin &&
          -f /lib/firmware/xone_dongle_02f9.bin && -f /lib/firmware/xone_dongle_091e.bin ]]; then
        echo "Keeping existing xone driver and firmware."
        exit 0
    fi
elif [[ ! -d /lib/modules/$kernel/build ]]; then
    echo "Reboot into the updated kernel and rerun $0 --xone." >&2
    exit 1
fi

tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
git clone --depth 1 --branch v0.5.8 https://github.com/dlundqvist/xone.git "$tmp/xone"
cd "$tmp/xone"
[[ $(git rev-parse HEAD) == f2aa9fe01103d7600553b505b298ff0bd47ff280 ]] || { echo "Unexpected xone revision." >&2; exit 1; }
if [[ -z $driver ]]; then
    sudo ./install.sh
    check_xone
fi
sudo ./install/firmware.sh

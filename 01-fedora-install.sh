#!/usr/bin/env bash
# 01 | Fedora 45 Minimal to GNOME on this NVIDIA desktop
# Run from the console after installing the OS. Offers to grow a small
# XFS root on LVM before updating Fedora. Adds GNOME,
# RPM Fusion, NVIDIA and video codecs, then enables graphical login.
# Wait for the signed NVIDIA module, then follow the MOK instructions.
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

# Automatic partitioning left most of this desktop's SSD free inside LVM.
offer_root_expansion() {
    local lv=/dev/fedora/root source fstype size report current free total answer
    if $dry_run; then
        echo "Only after confirmation on a small XFS root with free space in LVM"
        run sudo lvextend -r -l +100%FREE "$lv"
        return
    fi

    read -r source fstype size < <(findmnt -rnbo SOURCE,FSTYPE,SIZE /)
    (( size <= 15 * 1024**3 )) || return 0
    df -h /
    if [[ $fstype != xfs || ! $source -ef $lv ]]; then
        echo "Small root filesystem. Check the disk layout manually before installing."
        return
    fi

    # Only offer the single-disk, single-volume layout used on this PC.
    report=$(sudo lvs --noheadings --units g --nosuffix -o lv_size,vg_free,vg_size \
        --select 'lv_size<=15g && lv_layout=linear && pv_count=1 && lv_count=1 && vg_free_count>0' "$lv")
    if [[ -z $report ]]; then
        echo "No matching LVM layout with free space. Leaving / unchanged."
        return
    fi
    read -r current free total <<< "$report"
    echo "Small root volume ($lv, $current GiB) with $free GiB free in the fedora group."
    echo "This will use all free space in fedora. XFS cannot be shrunk in place."
    if [[ -t 0 ]] && read -r -p "Expand / to $total GiB now? [y/N] " answer &&
        [[ ${answer,,} == y || ${answer,,} == yes ]]; then
        sudo lvextend -r -l +100%FREE "$lv"
        df -h /
    else
        echo "Leaving / unchanged."
    fi
}

offer_root_expansion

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

# The RPM starts akmods in the background. A foreground run waits on its
# lock and covers a newer kernel installed by the initial upgrade.
key=/etc/pki/akmods/certs/public_key.der
if $dry_run; then
    kernel='newest-installed-kernel'
else
    kernel=$(rpm -q kernel-core --qf '%{VERSION}-%{RELEASE}.%{ARCH}\n' | sort -V | tail -1)
fi
echo "Waiting for the NVIDIA module for $kernel. Keep the system running."
run sudo akmods --kernels "$kernel" --akmod nvidia
if $dry_run; then
    run modinfo -k "$kernel" -F signer nvidia
elif ! signer=$(modinfo -k "$kernel" -F signer nvidia) || [[ -z $signer ]]; then
    echo "NVIDIA module missing or unsigned for $kernel. Check /var/cache/akmods/nvidia/ before rebooting." >&2
    exit 1
else
    echo "NVIDIA module signed by $signer"
fi

run sudo systemctl enable gdm.service
run sudo systemctl set-default graphical.target

if $dry_run; then
    run sudo mokutil --test-key "$key"
else
    # Fedora 45's mokutil can return success even for an unenrolled key.
    status=$(sudo mokutil --test-key "$key") || [[ $status == *"is not enrolled"* ]]
    echo "$status"
    if [[ $status == *"is not enrolled"* ]]; then
        echo "Before rebooting, request enrollment and set a temporary password"
        echo "  sudo mokutil --import $key"
        echo "  sudo mokutil --list-new"
    fi
fi
echo "If enrollment is pending, choose Enroll MOK → Continue → Yes at boot, enter the password and reboot."
echo "Use systemctl reboot. Verify NVIDIA in GNOME before running ./02-fedora-image.sh."

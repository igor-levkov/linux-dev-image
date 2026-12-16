#!/usr/bin/env bash
# 05 | Separate in-place upgrade from Fedora 44 to 45
# Skip this script on a fresh install. Run prepare on 44, reboot, then run
# download on 44. Trigger the offline upgrade manually and run check on 45.
# Each phase runs separately. No automatic reboot or post-upgrade cleanup.
set -euo pipefail

dry_run=false
if [[ ${1:-} == --dry-run ]]; then dry_run=true; shift; fi
(( $# == 1 )) || { echo "Usage: $0 [--dry-run] prepare|download|check" >&2; exit 1; }

run() {
    if $dry_run; then printf '%q ' "$@"; echo; else "$@"; fi
}

case $1 in
    prepare|download) required=44 ;;
    check) required=45 ;;
    *) echo "Expected prepare, download or check." >&2; exit 1 ;;
esac
if ! $dry_run && [[ $EUID == 0 || $(rpm -E %fedora) != "$required" || $(uname -m) != x86_64 ]]; then
    echo "Run as a regular user on Fedora $required x86_64." >&2
    exit 1
fi

case $1 in
    prepare)
        run sudo dnf5 upgrade --refresh
        echo "Reboot into the updated kernel, then run ./05-fedora-upgrade.sh download."
        ;;
    download)
        run sudo dnf5 system-upgrade download --releasever=45
        echo "Save your work, then run sudo dnf5 system-upgrade reboot when ready."
        ;;
    check)
        run dnf5 repoquery --duplicates
        run dnf5 repoquery --extras
        ;;
esac

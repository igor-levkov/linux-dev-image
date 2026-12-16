#!/usr/bin/env bash
# 00 | Before reinstalling Fedora
# Mount User Data and stop work on the projects first. Save Development,
# wallpapers, dotfiles and keys to a dated backup. Includes Git history,
# local changes and secrets in plain text. Documents syncs via Synology.
set -euo pipefail
umask 077

dry_run=false
if [[ ${1:-} == --dry-run ]]; then dry_run=true; shift; fi
(( $# <= 1 )) || { echo "Usage: $0 [--dry-run] [mount-point]" >&2; exit 1; }
disk=${1:-"/run/media/$(id -un)/User Data"}
out="$disk/BackUp/Fedora/$(date +%Y-%m-%d_%H-%M-%S)"

files=(Development)
for path in Pictures/wallpapers .ssh .aws/config .aws/credentials .certs .local/share/mkcert \
    .gitconfig .inputrc .bashrc .bashrc.d .bash_profile .profile .npmrc \
    .config/kitty .config/starship.toml; do
    if [[ -e $HOME/$path ]]; then files+=("$path"); fi
done

# Keep build/ and dist/ because some projects store source files there.
exclude=(--exclude={node_modules,.venv,__pycache__,target,.zig-cache,zig-out}
         --exclude={.next,.aws-sam,.serverless,.esbuild,.prisma-client,.n8n})
echo "Unencrypted backup including private keys and credentials: $out/home.tar.gz"
printf '  ~/%s\n' "${files[@]}"
printf '  %s\n' "${exclude[@]}"
if $dry_run; then exit 0; fi

if (( EUID == 0 )) || ! mountpoint -q -- "$disk" || [[ $disk -ef / ]]; then
    echo "Run as your regular user with the backup drive mounted at $disk." >&2
    exit 1
fi
mkdir -p -- "$disk/BackUp/Fedora"
mkdir -- "$out"

tar -czf "$out/home.tar.gz.partial" "${exclude[@]}" -C "$HOME" "${files[@]}"
cd "$out"
tar -dzf home.tar.gz.partial -C "$HOME"
mv home.tar.gz.partial home.tar.gz
sha256sum home.tar.gz > SHA256SUMS
echo "Verified $out/home.tar.gz"

#!/usr/bin/env bash
# 00 | Before reinstalling Fedora
# Mount User Data and stop work on the projects first. Save projects,
# Firefox sessions, wallpapers, dotfiles and keys. Includes Git history,
# local changes and secrets in plain text. Documents syncs via Synology.
set -euo pipefail
umask 077

dry_run=false
if [[ ${1:-} == --dry-run ]]; then dry_run=true; shift; fi
(( $# <= 1 )) || { echo "Usage: $0 [--dry-run] [mount-point]" >&2; exit 1; }
disk=${1:-"/run/media/$(id -un)/User Data"}
out="$disk/BackUp/Fedora/$(date +%Y-%m-%d_%H-%M-%S)"

# Keep coexisting project directories separate. Normalize a legacy root in the archive.
files=()
for path in Projects projects Development; do
    if [[ -d $HOME/$path ]]; then files+=("$path"); fi
done
(( ${#files[@]} )) || { echo "No projects directory found in $HOME." >&2; exit 1; }

archive_names=()
source_names=()
if [[ ${files[0]} != Projects ]]; then
    old=${files[0]}
    # Rename archive entries and hard links, leaving symlink targets untouched.
    archive_names=(--transform="flags=rh;s,^${old}\(/\|$\),Projects\1,")
    source_names=(--transform="flags=rh;s,^Projects\(/\|$\),${old}\1,")
    echo "Saving ~/$old as Projects/ in the archive."
fi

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

# Firefox writes recovery snapshots while running and sessionstore on exit.
# Copy separately so an update during tar verification cannot invalidate the archive.
sessions=()
artifacts=(home.tar.gz)
for profile in "$HOME"/{.mozilla/firefox,.config/mozilla/firefox}/*; do
    [[ -d $profile ]] || continue
    for file in "$profile"/{sessionstore.jsonlz4,sessionstore-backups/recovery.{jsonlz4,baklz4}}; do
        [[ -s $file ]] || continue
        sessions+=("$file")
        artifacts+=("firefox/${#sessions[@]}-${profile##*/}/sessionstore.jsonlz4")
        break
    done
done
echo "Firefox sessions found: ${#sessions[@]} (unencrypted, may include cookies and form data)"
if $dry_run; then exit 0; fi

if (( EUID == 0 )) || ! mountpoint -q -- "$disk" || [[ $disk -ef / ]]; then
    echo "Run as your regular user with the backup drive mounted at $disk." >&2
    exit 1
fi
mkdir -p -- "$disk/BackUp/Fedora"
mkdir -- "$out"

for i in "${!sessions[@]}"; do
    dest="$out/${artifacts[i+1]}"
    mkdir -p -- "${dest%/*}"
    cp -- "${sessions[i]}" "$dest"
done

tar -czf "$out/home.tar.gz.partial" "${archive_names[@]}" "${exclude[@]}" -C "$HOME" "${files[@]}"
cd "$out"
tar -dzf home.tar.gz.partial "${source_names[@]}" -C "$HOME"
mv home.tar.gz.partial home.tar.gz
sha256sum "${artifacts[@]}" > SHA256SUMS
echo "Verified $out/home.tar.gz"

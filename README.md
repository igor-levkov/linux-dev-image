# Fedora 45 Minimal · GNOME · NVIDIA

This is my setup for an x86_64 development PC. A fresh installation needs
only **01 and 02**. Run each script separately as a regular user with
`sudo` access and an internet connection.

| Script | When to run it | What it does |
|---|---|---|
| [00-fedora-backup.sh](00-fedora-backup.sh) | Before reinstalling | Backs up projects, keys, settings and wallpapers to User Data and compares the archive with the original files. |
| [01-fedora-install.sh](01-fedora-install.sh) | From the Fedora 45 Minimal console | Updates Fedora, installs GNOME, Kitty, Firefox, RPM Fusion, NVIDIA drivers and video codecs, and enables graphical login. |
| [02-fedora-image.sh](02-fedora-image.sh) | In Kitty on GNOME after rebooting | Installs development tools and work apps, then configures the terminal and desktop. |
| [03-fedora-extra.sh](03-fedora-extra.sh) | Optional, after 02 | Installs Discord, Telegram, GIMP, qBittorrent and Podman Desktop from Flathub. |
| [04-fedora-gaming.sh](04-fedora-gaming.sh) | Optional, after 02, independent of 03 | Installs Steam and RetroArch from Flathub, Nestopia from RPM Fusion and steam-devices and xone for controllers. |
| [05-fedora-upgrade.sh](05-fedora-upgrade.sh) | Only for an in-place upgrade from Fedora 44 to 45 | Prepares the system, downloads the upgrade and checks packages in separate steps. Skip this for a fresh installation. |

## Before reinstalling

Mount the `User Data` drive and close applications that write to your projects.

```bash
./00-fedora-backup.sh --dry-run
./00-fedora-backup.sh
```

The backup goes to `/run/media/$USER/User Data/BackUp/Fedora/<date_time>/`.
To use another drive, pass its mount point as the first positional argument.

**The archive is unencrypted.** Keep it on a trusted drive. It contains
`~/Development` including Git history, local changes and `.env` files, SSH
keys, AWS configuration and credentials, certificates, settings for Git,
Bash, npm, Kitty and Starship, and `Pictures/wallpapers`.

The script excludes dependency directories, build caches and `.n8n`.
Run `--dry-run` to see the full list.

The archive omits `Documents` (Synology Drive), downloads, Podman volumes
and anything outside the listed paths. Check that Synology has finished
syncing. In VS Code, run `Settings Sync: Show Synced Data` to check the
last sync of settings and extensions.

Run `sha256sum -c SHA256SUMS` in the backup directory before reinstalling.
Make sure the backup includes your latest local changes.

After installation, extract the archive to a new directory and restore
only the files you need.

```bash
mkdir ~/fedora-restore
tar -xzf home.tar.gz -C ~/fedora-restore
```

## Fresh installation

Keep the entire repository, including hidden files, for steps 01 and 02.
If you do not have a copy, run `sudo dnf5 install git` and clone the version
with the numbered scripts. Open the repository directory. To preview
commands, add `--dry-run` immediately after the script name.

```bash
./01-fedora-install.sh --dry-run
./01-fedora-install.sh
```

Wait for the NVIDIA module build to finish before rebooting. Check the
module for the newest installed kernel. With Secure Boot enabled, follow
the instructions in `/usr/share/doc/akmods/README.secureboot`.

```bash
kernel=$(rpm -q kernel-core --qf '%{VERSION}-%{RELEASE}.%{ARCH}\n' | sort -V | tail -1)
modinfo -k "$kernel" -F version nvidia
```

After a successful check, reboot, sign in to GNOME and open Kitty in the
same directory.

```bash
./02-fedora-image.sh
```

The script keeps existing Git, Readline, Kitty and Starship configurations.
Fedora 45's default `~/.bashrc` loads the [Starship setup](.bashrc.d/starship.sh)
from `~/.bashrc.d/`. Step 02 skips this file if `~/.bashrc` already
initializes Starship. See [.inputrc](.inputrc) for Bash completion settings.

Rerunning 02 reapplies GNOME favorites, US/RU keyboard layouts, mouse
settings, screen locking and keyboard shortcuts.
Open a new Kitty window to check the setup. Run `gh auth login` for GitHub
and sign in to Settings Sync in VS Code.

DNF updates Chrome, VS Code and ChatGPT. The first ChatGPT installation
uses the [public key](keys/chatgpt.asc) with fingerprint
`3BFA 0E4A E8B8 CC16 A2D9 BA68 4A3B 4A56 6C46 60E4`.
Step 02 pins the versions of draw.io, Starship and Meslo. Update the SHA256
checksum whenever you change a version. Reruns skip installed copies.

Disconnect Xbox devices before running 04. [xone](https://github.com/dlundqvist/xone)
uses DKMS and disables the stock xpad driver. The wireless adapter firmware
installer asks for confirmation. With Secure Boot enabled, also check the
DKMS module signature.

## In-place upgrade from Fedora 44 to 45

1. On Fedora 44, run `./05-fedora-upgrade.sh prepare` and reboot.
2. Run `./05-fedora-upgrade.sh download` and review the proposed transaction.
3. Save your work once the download finishes and run `sudo dnf5 system-upgrade reboot`.
4. On Fedora 45, run `./05-fedora-upgrade.sh check` to list duplicates and packages unavailable from the enabled repositories.

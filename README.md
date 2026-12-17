# Fedora 45 Minimal · GNOME · NVIDIA

This is my setup for an x86_64 development PC. A fresh installation needs
only **01 and 02**. Run each script separately as a regular user with
`sudo` access and an internet connection.

[Review prompt for the next Fedora release](REVIEW.md)

| Script | When to run it | What it does |
|---|---|---|
| [00-fedora-backup.sh](00-fedora-backup.sh) | Before reinstalling | Backs up projects, keys, settings, wallpapers and Firefox tabs to User Data and compares the archive with the original files. |
| [01-fedora-install.sh](01-fedora-install.sh) | From the Fedora 45 Minimal console | Updates Fedora, installs GNOME, Kitty, Firefox, RPM Fusion, NVIDIA drivers and video codecs, and enables graphical login. |
| [02-fedora-image.sh](02-fedora-image.sh) | In Kitty on GNOME after rebooting | Installs development tools and work apps, then configures the terminal and desktop. |
| [03-fedora-extra.sh](03-fedora-extra.sh) | Optional, after 02 | Installs Discord, Telegram, GIMP, qBittorrent and Podman Desktop from Flathub. |
| [04-fedora-gaming.sh](04-fedora-gaming.sh) | Optional, after 02, independent of 03 | Installs Steam and RetroArch from Flathub, Nestopia from RPM Fusion and steam-devices from Fedora. Add `--xone` for the Xbox Wireless Adapter. |
| [05-fedora-upgrade.sh](05-fedora-upgrade.sh) | Only for an in-place upgrade from Fedora 44 to 45 | Prepares the system, downloads the upgrade and checks packages in separate steps. Skip this for a fresh installation. |

## Before reinstalling

Check that [main on GitHub](https://github.com/igor-levkov/linux-dev-image)
contains the scripts you intend to use. You will clone that branch after
installing Fedora.

Mount the `User Data` drive and close applications that write to your projects.

```bash
./00-fedora-backup.sh --dry-run
./00-fedora-backup.sh
```

The backup goes to `/run/media/$USER/User Data/BackUp/Fedora/<date_time>/`.
To use another drive, pass its mount point as the first positional argument.

**The archive is unencrypted.** Keep it on a trusted drive. It contains
`~/Projects` including Git history, local changes and `.env` files, SSH
keys, AWS configuration and credentials, certificates, settings for Git,
Bash, npm, Kitty and Starship, and `Pictures/wallpapers`.

If `~/Projects` does not exist, 00 stores `~/projects` or `~/Development`
under the name `Projects` in the archive only. If several project directories
exist, it keeps their contents separate. Run `--dry-run` to see the paths
and exclusions, including dependency directories, build caches and `.n8n`.

The archive omits `Documents` (Synology Drive), downloads, Podman volumes
and anything outside the listed paths. Check that Synology has finished
syncing. In VS Code, run `Settings Sync: Show Synced Data` to check the
last sync of settings and extensions.

Step 00 saves the most recent Firefox session for each local profile under
`firefox/` next to the archive. Firefox can stay open, but very recent tab
changes may still be in memory. Private windows are excluded. Session files
are unencrypted and can contain browsing history, cookies and form data.
If no session is available, 00 reports it and continues.

Run `sha256sum -c SHA256SUMS` in the backup directory before reinstalling.
Make sure the backup includes your latest local changes.

## Fresh installation

Download [Fedora Everything 45 Network Install for x86_64](https://download.fedoraproject.org/pub/fedora/linux/releases/45/Everything/x86_64/iso/Fedora-Everything-netinst-x86_64-45-1.4.iso)
and write the ISO to a USB drive with Fedora Media Writer. In the installer,
connect to the internet, select **Fedora Custom Operating System** with no
additional package groups and create a user with `sudo` access.

### Disk space and LVM

On this PC automatic partitioning gave `/` 15 GiB and left about 206 GiB
free **inside** the LVM volume group. Both `/home` and `/var` share `/`.

Before updating Fedora, step 01 offers to expand `/` if it uses XFS on
`fedora/root` (15 GiB or less) and the group has one physical volume,
one linear logical volume and free space. The prompt shows the current
and proposed sizes.

Enter `y` or `yes` to grow the volume and filesystem with
`sudo lvextend -r -l +100%FREE /dev/fedora/root`. This uses **all** free
space in the group, leaving none for new volumes or snapshots. XFS cannot
be shrunk in place. Press Enter to continue without resizing. The script
skips resizing in noninteractive and `--dry-run` sessions.

To inspect the layout manually, run

```bash
df -h /
lsblk -o NAME,SIZE,FSTYPE,MOUNTPOINTS
sudo vgs
sudo lvs
```

### Install the desktop

From the Fedora Minimal console, clone the repository into
`~/Projects/development/infrastructure`. You can leave the backup drive
disconnected for this step.

```bash
sudo dnf5 install git
mkdir -p ~/Projects/development/infrastructure
cd ~/Projects/development/infrastructure
git clone https://github.com/igor-levkov/linux-dev-image.git
cd linux-dev-image
./01-fedora-install.sh
```

To preview commands, add `--dry-run` immediately after the script name.

### NVIDIA and Secure Boot

Keep Secure Boot enabled. Wait for step 01 to finish, even after DNF says
the driver is installed. The script waits for akmods, checks that the
newest installed kernel has a signed NVIDIA module and tests the current
akmods key. A key from an earlier installation can still be enrolled.
To repeat the checks manually, run

```bash
kernel=$(rpm -q kernel-core --qf '%{VERSION}-%{RELEASE}.%{ARCH}\n' | sort -V | tail -1)
modinfo -k "$kernel" -F version nvidia
modinfo -k "$kernel" -F signer nvidia
sudo mokutil --test-key /etc/pki/akmods/certs/public_key.der
```

If the module is missing or `signer` is empty, inspect the build logs in
`/var/cache/akmods/nvidia/` before rebooting. If `mokutil` reports
`is not enrolled`, request enrollment and set a temporary password.

```bash
sudo mokutil --import /etc/pki/akmods/certs/public_key.der
sudo mokutil --list-new
```

If the key is already pending, skip the import. An empty `--list-new`
means there is no pending request. Reboot with `systemctl reboot`.
If you requested enrollment, select **Enroll MOK → Continue → Yes**,
enter the password using the QWERTY layout and select **Reboot**.
See `/usr/share/doc/akmods/README.secureboot` for details.

Sign in to GNOME, open Kitty and verify that the key is enrolled and the
NVIDIA modules are loaded.

```bash
sudo mokutil --test-key /etc/pki/akmods/certs/public_key.der
lsmod | grep '^nvidia'
```

If GNOME starts with `nouveau`, check the current key again. A reboot
alone cannot enroll it. For the fallback log, run
`journalctl -b -u nvidia-fallback.service`.

### Development environment

Once the checks pass, run the second script from the repository.

```bash
cd ~/Projects/development/infrastructure/linux-dev-image
./02-fedora-image.sh
```

Step 02 uses the existing Projects folder from `xdg-user-dir PROJECTS`,
including localized names such as `~/Проекты`. It applies Paper's green
flask to the folder and places its bookmark below Documents in Nautilus.
The sidebar uses the symbolic flask unless a custom override already exists.
If Projects is missing or points to the home directory, 02 skips this step.

The script keeps existing Git, Readline, Kitty and Starship configurations.
Fedora 45's default `~/.bashrc` loads the [Starship setup](.bashrc.d/starship.sh)
from `~/.bashrc.d/`. Step 02 skips this file if `~/.bashrc` already
initializes Starship. See [.inputrc](.inputrc) for Bash completion settings.

Rerunning 02 reapplies GNOME favorites, US/RU keyboard layouts, mouse
settings, the 10-minute idle timeout and keyboard shortcuts. It assigns
`Super+T` to Kitty only when the list of custom shortcuts is empty.
Open a new Kitty window to check the setup. Run `gh auth login` for GitHub
and sign in to Settings Sync in VS Code.

DNF updates Chrome, VS Code and ChatGPT. The first ChatGPT installation
uses the [public key](keys/chatgpt.asc) with fingerprint
`3BFA 0E4A E8B8 CC16 A2D9 BA68 4A3B 4A56 6C46 60E4`.
Step 02 pins the versions of draw.io, Starship and Meslo. Update the SHA256
checksum whenever you change a version. Reruns skip installed copies.

### Games and the Xbox Wireless Adapter

For games with the stock xpad driver, run `./04-fedora-gaming.sh`.
For the Xbox Wireless Adapter, unplug Xbox devices and run
`./04-fedora-gaming.sh --xone`. This also installs the games.

[xone](https://github.com/dlundqvist/xone) uses DKMS and disables xpad
and mt76x2u. The firmware installer asks for confirmation. Step 04 checks
the DKMS status and looks for the xone_dongle module for the running kernel.
It stops if an existing installation is incomplete and leaves it intact.
With Secure Boot enabled, check the module signature and confirm that the
module loads when you reconnect the adapter. Running 04 without `--xone`
leaves an existing driver in place.

## Restore personal data after 02

Open Files in GNOME and select `User Data` in the sidebar. Find the backup
under `BackUp/Fedora`, open a terminal in its directory and run
`sha256sum -c SHA256SUMS`. If verification succeeds, extract the archive
into a new directory and restore the files you need.

```bash
mkdir -m 700 ~/fedora-data && tar -xzf home.tar.gz -C ~/fedora-data
```

For older archives, rename the extracted project directory in the staging
area. Set the previous checkout aside to keep its Git history separate from
the fresh clone. Copy the remaining projects, skipping existing files.

```bash
(
    set -e
    cd ~/fedora-data
    for old in projects Development; do
        if [[ -d $old && ! -e Projects ]]; then mv -T "$old" Projects; fi
    done
    repo=Projects/development/infrastructure/linux-dev-image
    if [[ -d $repo ]]; then mv -T "$repo" linux-dev-image-backup; fi
    cp -a --update=none Projects/. ~/Projects/
)
```

Review any remaining `Development` or `projects` directories under
`~/fedora-data` separately. Check `~/fedora-data/linux-dev-image-backup`
for local changes before deleting the extracted copy.

### Restore Firefox tabs

In Firefox, open `about:support` and open the profile directory. Quit Firefox
completely. Move the existing `sessionstore.jsonlz4`, if any, to a safe place.
Copy the desired `sessionstore.jsonlz4` from the backup's `firefox/` directory
into the new profile directory. Start Firefox and use **History → Restore
Previous Session** if needed. See [Mozilla’s recovery instructions](https://support.mozilla.org/en-US/kb/how-restore-browsing-session-backup).

## Recover from empty DNF5 state files

If DNF5 reports `key "version" not found` under `/usr/lib/sysimage/libdnf5`,
check all the TOML files. On this PC several were empty, so moving just
one exposed the next error. Wait for any package operations to finish.

```bash
sudo ls -lh /usr/lib/sysimage/libdnf5/*.toml
```

If the reported file is **zero bytes**, move only empty TOML files to a
backup directory and check DNF5. Leave nonempty files and the transaction
history in place. For a nonempty file, see `man dnf5-system-state`.

```bash
(
    set -e
    cd /usr/lib/sysimage/libdnf5
    backup=$(sudo mktemp -d ./backup.XXXXXXXX)
    sudo find . -maxdepth 1 -type f -name '*.toml' -empty -exec mv -t "$backup" -- {} +
    dnf5 --cacheonly repoquery --installed dnf5
    sudo dnf5 check
)
```

The query should print the installed DNF5 package. A successful check
can be silent. [DNF5 regenerates the files](https://dnf5.readthedocs.io/en/latest/misc/system-state.7.html)
on the next successful transaction. Package installation reasons and
repository information may be incomplete afterwards.

## In-place upgrade from Fedora 44 to 45

1. On Fedora 44, run `./05-fedora-upgrade.sh prepare` and reboot.
2. Run `./05-fedora-upgrade.sh download` and review the proposed transaction.
3. Save your work once the download finishes and run `sudo dnf5 system-upgrade reboot`.
4. On Fedora 45, run `./05-fedora-upgrade.sh check` to list duplicates and packages unavailable from the enabled repositories.

# Review before reinstalling Fedora

Ask Codex to “Review this setup for Fedora 46 using REVIEW.md”.
Substitute the release you plan to use. If no version is specified, use
the target in the README.

## Task

Review every script, the README and all configuration files in this repository.
This is my personal development PC. I start with Fedora Minimal and add tools
as needed. Keep reinstalls simple, prefer built-in GNOME features and preserve
compatibility with future Fedora releases.

Start with a read-only review. Compare the working tree, HEAD and available
branches on origin. Account for uncommitted changes. Leave the system and
repository untouched. Do not run an installation, upgrade or backup. Do not
read secrets or shell history. If agents are available, split the base system,
desktop settings and application sources among them. Cross-check their findings.

## Checks

1. Walk through the process from backup to the first working session. What
   does a clean machine without Git need before step 01? Check local restore,
   paths with spaces, reboot order, NVIDIA with Secure Boot and DKMS signing.
   Review the DNF5 upgrade from the previous release separately.
2. Compare settings with actual defaults on the target Fedora Minimal system
   with GNOME. Look for newly built-in features such as creating an empty file
   in Nautilus. Preserve my keyboard layouts, mouse settings, favorites order,
   Super+T for Kitty and other personal preferences. Avoid adding shortcuts.
3. Prefer signed RPMs, upstream repositories and Fedora packages. Identify
   both the application publisher and package maintainer. Check the publisher
   on Flathub for Flatpaks. Consider updates, file access and the number of
   host dependencies. Assess Steam and other heavyweight apps separately.
4. Compare DNF5 transactions before and after the proposed changes in an
   isolated installroot with `--assumeno`. Include the core group, kernel and
   package sources. Measure the actual change in RPM count alongside any
   reduction in script length. Avoid bulk removals and global changes to
   dependency handling.
5. Run `bash -n`, ShellCheck and every `--dry-run` mode. Reapply settings in
   an isolated profile. Verify that unrelated settings survive and shortcuts
   stay unique. Check download versions and checksums against official releases.

## Discussion

Save the detailed report outside the repository. Include file and line
references, primary sources, test results and simulation limits. Start with
risks to data, boot and installation, then discuss simplifications. Keep chat
messages short and in Russian. Discuss one question at a time. Explain what
each item does, how the change would help and what I would lose. Wait for
my decision on each item.

Apply only approved changes and verify them. Leave the changes for my review.
Only stage, commit or push when explicitly asked.

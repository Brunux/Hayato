# Lane A: Core OS & boot (`core/`) - audit 2026-11-28

Scope: `core/` only (read-only). `bash tests/run.sh` passes (17 tests in the last suite shown; 0 failed); `bash -n` is clean on all `scripts/*.sh`, `boot/*.sh`, `tests/*.sh`. shellcheck is not installed, so shell review was manual.
Documented decisions respected (not reported): ssh disabled by default, default `brunux/debian` live account, `install-emmc.sh` as a manual fallback, `--one-file-system` backups, install-kpart keeping a single kernel partition.

### A-001 UEFI rollback kernel is pruned on any second sync of the same kernel
- Severity: P1
- Confidence: confirmed (code reading)
- Where: core/boot/uefi.sh:128-146
- Evidence:
```
prev_rel="$(sed -n 's|^linux .../hayato/vmlinuz-||p' "$esp/loader/entries/hayato.conf" | head -n1)"
if [ -n "$prev_rel" ] && [ "$prev_rel" != "$rel" ] && [ -f ... ]; then  # writes hayato-prev.conf
...
if [ "$old_rel" != "$rel" ] && [ "$old_rel" != "$prev_rel" ]; then rm -f "$old_f"; fi
```
- Failure scenario: `apt upgrade` installs kernel N+1: sync #1 writes `hayato-prev.conf` -> N and keeps N's files. Any later `update-initramfs -u` (firmware/module package upgrade; the stamp in `/run/hayato-boot-synced-<ver>` is keyed on initrd mtime:size, so it re-runs) calls `boot_install` again. `prev_rel` is re-read from `hayato.conf` and now equals `rel`, so the prune loop deletes N's vmlinuz/initrd while `hayato-prev.conf` still lists "Hayato (previous: N)". Selecting it in systemd-boot fails with file-not-found, so the rollback slot is gone exactly when needed.
- Fix direction: derive `prev_rel` from `hayato-prev.conf` when `prev_rel == rel` (keep the existing prev), and prune only files not referenced by either entry. Add a two-run test for `boot_install` in `tests/`.
- Verdict: CONFIRMED — uefi.sh:128-146 re-reads prev_rel from hayato.conf (==rel on 2nd run), skips hayato-prev.conf rewrite and prunes N; the hook is also installed in initramfs/post-update.d so any initrd change re-runs it.

### A-002 install-kpart post-write verification cannot fail
- Severity: P2 (was P1; changed by verifier)
- Confidence: confirmed
- Where: core/scripts/install-kpart.sh:169-170 (also: no read-back compare after `dd`)
- Evidence:
```
futility show "$PART" 2>/dev/null | grep -E 'Kernel partition|Header version|Body verification' ||
	warn "could not re-read the kernel partition with futility"
```
- Failure scenario: the grep matches the text "Body verification" whether the line says "succeeded" or "failed", and only a total futility failure produces a warn (never a non-zero exit). A short or corrupt write (eMMC error, ENOSPC-like I/O error after `conv=fsync`) is reported as "Done. Reboot to run the new kernel". The backup it points to is in root's cache, and the device is already unbootable on the next boot (single kernel partition, no A/B).
- Fix direction: after `sync`, `cmp -n "$(stat -c %s "$IMG")" "$IMG" "$PART"` and `kpart_verify "$PART"` (which dies on a failed body), and exit non-zero on mismatch while re-writing the saved backup automatically. Rule to add to AGENTS.md: "every kpart write is read back and compared".
- Verdict: PLAUSIBLE (Severity P1 -> P2) — verification is cosmetic as stated, but install-kpart runs `set -euo pipefail`, so a dd I/O/short-write error (conv=fsync) already aborts non-zero; only silent corruption escapes.

### A-003 zz-hayato-boot hook failure leaves dpkg half-configured
- Severity: P1
- Confidence: likely
- Where: core/scripts/build-core-deb.sh:113 (`set -eu`) and :139 (`install-boot.sh` call); same text installed by rootfs-setup.sh:~327
- Evidence:
```
set -eu
...
CONFIRM=yes TARGET_KERNEL_RELEASE="$ver" /usr/libexec/hayato/install-boot.sh
```
- Failure scenario: any `die` in `install-kpart.sh` (no `kern_guid=` in /proc/cmdline when the board was started by a different loader or kexec, `findfs` miss, kpart does not fit, `depthchargectl` error, `/usr/lib/linux-image-$ver` cp failure) makes the kernel `postinst.d` / `update-initramfs` run fail. The `linux-image-*` package ends unconfigured and every later `apt upgrade` is blocked until `dpkg --configure -a` succeeds. The old kpart is untouched (safe), but the system cannot be upgraded.
- Fix direction: decide per failure class. Failure of the boot sync should print a loud warning and exit 0 (leave the stamp unset), because the kernel files themselves installed correctly. Add the rule to AGENTS.md ("boot hooks never fail the package transaction").
- Verdict: CONFIRMED — hook is `set -eu` with an unguarded install-boot.sh call; any install-kpart `die` fails run-parts and leaves linux-image unconfigured; core/AGENTS.md documents no opposite decision.

### A-004 lib.sh aborts under `set -u` when HOME is unset (hook from systemd/unattended upgrades)
- Severity: P2 (was P1; changed by verifier)
- Confidence: suspect
- Where: core/scripts/lib.sh:53 (`_invoking_home="$HOME"`), sourced by install-boot.sh (`set -euo pipefail`)
- Evidence:
```
if [ -n "${SUDO_USER:-}" ]; then ... else _invoking_home="$HOME"; fi
```
- Failure scenario: dpkg hooks fired from a systemd service (apt-daily-upgrade, unattended-upgrades) run as root and may not have `HOME` in the environment. `$HOME` unbound makes `install-boot.sh` exit before any boot sync, and via A-003 the kernel package fails. Interactive `sudo apt upgrade` hides it. It also makes the runtime tooling create `/root/.cache/debian-aarch64/{work,src}` as a side effect of `source lib.sh`.
- Fix direction: `${HOME:-/root}`, and do not mkdir the build tree when running from `/usr/libexec/hayato` (booted device); on a device `WORK_DIR` should be `/var/tmp/hayato` or `/run`.
- Verdict: PLAUSIBLE (Severity P1 -> P2) — `set -u` abort on unset HOME reproduced, but no shipped trigger: unattended-upgrades/packagekit not installed and all hayato apt paths go through sudo (sets HOME/SUDO_USER).

### A-005 Every boot sync leaves a 128 MiB kernel-partition backup, never pruned
- Severity: P2
- Confidence: likely
- Where: core/scripts/install-kpart.sh:160-163
- Evidence:
```
BACKUP="$WORK_DIR/kpart-backup-$(date +%Y%m%d-%H%M%S).img"
dd if="$PART" of="$BACKUP" bs=1M 2>/dev/null
```
- Failure scenario: from the apt hook `WORK_DIR=/root/.cache/debian-aarch64/work`. Each kernel upgrade, and each `update-initramfs -u` that changes the initrd, adds 128 MiB on the eMMC root (A-001 style re-runs make this frequent). Nothing ever deletes them, and the README tells the user to "keep it until it has booted". A small root eventually reaches ENOSPC, which then fails dpkg (A-003).
- Fix direction: keep only the last 2 backups (`ls -t | tail -n +3 | xargs rm`), store them under `/var/lib/hayato/`, and skip the backup when the PART content already equals the new IMG.

### A-006 Hook writes the kpart for an older kernel when `update-initramfs -k all` runs
- Severity: P1
- Confidence: suspect
- Where: core/scripts/install-kpart.sh:83-84, core/scripts/build-core-deb.sh:139
- Evidence:
```
if [ -n "${TARGET_KERNEL_RELEASE:-}" ]; then KERNEL_RELEASE="$TARGET_KERNEL_RELEASE"
```
- Failure scenario: `update-initramfs -u -k all` (or reinstalling an older `linux-image-*`) calls the hook once per installed version, and depthcharge honours `TARGET_KERNEL_RELEASE` blindly. The last processed version wins, so the kpart can end up holding the older kernel while `/boot/dtbs` was last replaced by whichever `$ver` ran. The uefi/extlinux backends ignore the target and always choose `sort -V | tail -1` (newest), so the three backends disagree about which kernel is bootable after the same apt run.
- Fix direction: in `install-kpart.sh` ignore `TARGET_KERNEL_RELEASE` unless it is the newest complete kernel (the same selection uefi/extlinux use), or make all three honour the same rule. State the rule in AGENTS.md Pluggable Boot Backend Contract.
- Verdict: CONFIRMED — the hook is also in initramfs/post-update.d and update-initramfs `-k all` iterates `linux-version sort --reverse` (newest first), so the OLDEST kernel is written last to the kpart.

### A-007 No error-path cleanup in write-sd.sh / install-emmc.sh / restore-system.sh
- Severity: P2 (was P1; changed by verifier)
- Confidence: confirmed
- Where: core/scripts/write-sd.sh:46-58, core/scripts/install-emmc.sh:61-100, core/scripts/restore-system.sh:114,205-258 (only `rm -f $_ftmp` is trapped)
- Evidence:
```
boot_layout_mount "$BLOCK" "$MNT"      # mounts root (+ boot / boot/efi)
log "Copying root filesystem"; rsync ...   # set -e: any failure exits here
```
- Failure scenario: rsync/tar failure (ENOSPC, I/O error, Ctrl-C), a missing `/sbin/init` check `die`, or a `boot_install` failure exits with the card or eMMC still mounted under `$WORK_DIR/{sd,emmc,restore}-mnt-*`. The next run is refused by `boot_release` ("is mounted; unmount it first"), the desktop auto-mounter can grab it, and a user who unplugs the card without unmounting gets a dirty filesystem. `make-image.sh` already does this properly with a trap (make-image.sh:61).
- Fix direction: copy make-image's `trap 'boot_layout_umount "$MNT" || true' EXIT` pattern; add to AGENTS.md "any script that calls `boot_layout_mount` must trap `boot_layout_umount`".
- Verdict: CONFIRMED (Severity P1 -> P2) — no EXIT trap in write-sd/install-emmc (restore only traps $_ftmp); impact is a leftover mount and a refused re-run, recoverable, no data loss beyond the already-failed operation.

### A-008 `boot_layout_umount` swallows umount failure; release can be built from a still-mounted image
- Severity: P2 (was P1; changed by verifier)
- Confidence: likely
- Where: core/boot/uefi.sh:98-99, core/boot/extlinux.sh:98-99, core/scripts/lib-cgpt.sh:231-232 (called from make-image.sh:81-83)
- Evidence:
```
mountpoint -q "$mnt" && umount "$mnt" || true
```
- Failure scenario: `umount` fails with EBUSY (a stray process, `udisks`, a leftover `bind` mount), `|| true` hides it, `losetup -d "$LOOP"` marks the loop for autoclear, and `make-image.sh` runs `dist_assert_no_profile_bytes "$IMG"` and finishes with success while the ext4 is still mounted and dirty. `make-release.sh` then `xz`-compresses an image whose last blocks and journal are not written, and the byte scan reads the file through a different cache than the loop's.
- Fix direction: make the function return the umount status (and `sync` first); keep `|| true` only in the EXIT-trap call sites. Check `findmnt "$MNT"` is empty before compressing.
- Verdict: PLAUSIBLE (Severity P1 -> P2) — `|| true` does mask umount failure, but make-image runs `sync` before umount and EBUSY on a fresh loop mount needs an outside actor; the dirty-image outcome is unlikely.

### A-009 check-system.sh as root never re-execs as the session user (cause of check-system-as-root.txt diff)
- Severity: P2 (was P1; changed by verifier)
- Confidence: confirmed
- Where: core/scripts/check-system.sh:30-37
- Evidence:
```
for _p in /run/user/*; do
	[ -S "$_p/wayland-0" ] || continue
	...  su - "$_user" -c "XDG_RUNTIME_DIR='$_p' WAYLAND_DISPLAY=wayland-0 ..."
```
  `ls /run/user/1000` on this machine: `wayland-1`, `wayland-2` (sway), no `wayland-0`.
- Failure scenario: the root-to-session-user re-exec only matches the literal socket `wayland-0`. swayfx names its socket `wayland-1`/`wayland-2`, so the loop never fires and the whole 30-desktop.sh runs as root with `$HOME=/root` and root's runtime dir. That is why the root evidence shows 10+ spurious `FAIL [Session]` lines (`/root/.config/workstyle/config.toml is missing`, `sway -C` aborted, bar menus, idle screen, night light, clipboard) and no "session user is in group video" (check-core.sh:259 skips when `id -u` is 0). The same root run reveals A-010.
- Fix direction: match `"$_p"/wayland-*` (first socket) and export the matching `WAYLAND_DISPLAY`; when running as root and no session is found print one INFO line "checks run as root: session checks skipped" instead of running them. Also `--summary` is dropped on the re-exec because the `shift` happens before it (see A-011).
- Verdict: CONFIRMED (Severity P1 -> P2) — only `wayland-0` is matched; live $XDG_RUNTIME_DIR has wayland-1/wayland-2 only. Diagnostic-only impact (bogus FAILs), no boot/data effect.

### A-010 Unprivileged check reports "no Wi-Fi profile pins interface-name" without being able to look
- Severity: P2
- Confidence: confirmed
- Where: core/scripts/check-core.sh:314-318
- Evidence:
```
if grep -rqs '^interface-name=' /etc/NetworkManager/system-connections/ 2>/dev/null; then warn ...
elif [ "${_profiles:-0}" -ge 1 ]; then ok "no Wi-Fi profile pins an interface name"
```
  `/etc/NetworkManager/system-connections` is `drwx------ root`; check-system.txt prints OK, check-system-as-root.txt prints WARN for the same machine.
- Failure scenario: as the normal user the directory is unreadable, `grep -s` is silent, and the check prints OK for a profile that does pin `interface-name=` (real here: a profile pins it, so the non-root run is a false OK). A pinned name never activates on a differently named Wi-Fi interface.
- Fix direction: use `asroot grep` guarded by `PRIV`, with SKIP when privileged reads are not available (the pattern the Network section already uses for `iw`).

### A-011 `--summary` handling shifts the wrong argument and is lost on the root re-exec
- Severity: P2
- Confidence: confirmed
- Where: core/scripts/check-system.sh:15-26,36
- Evidence:
```
for arg in "$@"; do case "$arg" in --summary) SUMMARY_ONLY=1; shift ;; esac; done
```
- Failure scenario: `check-system.sh /repo --summary` shifts `/repo` instead of `--summary`, so `REPO="--summary"` and the repo lookup falls back to the script's own parent. For the re-exec, "$@" no longer contains `--summary`, so the child prints the full report.
- Fix direction: build the positional list explicitly (`args=()` loop) and pass `--summary` through.

### A-012 `upgrade-from-github` has no authenticity chain (checksums come from the same download)
- Severity: P1
- Confidence: confirmed
- Where: core/scripts/hayato-apt.sh:286-295, 312-317
- Evidence:
```
if [ -f "$dir/InRelease" ] && [ -f "$KEYRING_FILE" ] && command -v gpgv ...; then gpgv ... fi
if [ -f "$dir/SHA256SUMS" ]; then ( cd "$dir"; sha256sum -c --ignore-missing SHA256SUMS ); fi
apt-get install -y ... "${debs[@]}"
```
- Failure scenario: the GPG check is skipped silently when `InRelease` or `gpgv` is missing, and when it runs it only authenticates `InRelease` (a hash of `Packages`), never the `.deb` files that are then installed as root. The `.deb` files are checked only against the unsigned `SHA256SUMS` downloaded alongside them, which only detects corruption. Anyone who can modify release assets (or MITM before TLS pinning, or a compromised token) can ship a root-executing package (postinst runs as root).
- Fix direction: require `InRelease` and verify each `.deb` against the signed `Packages` SHA256 (or sign `SHA256SUMS`), `die` when the signature or `gpgv` is missing. Add a test with a throwaway key in `tests/test-apt.sh` (today only the unsigned path is tested). Handoff to G for the keyring-trust side (A-013).
- Verdict: CONFIRMED — gpgv is skipped silently when InRelease/keyring/gpgv is missing, and the .debs are checked only against the unsigned SHA256SUMS before apt-get install as root.

### A-013 `build-repo` silently emits an unsigned repository; release has no signed-metadata assertion
- Severity: P2 (was P1; changed by verifier)
- Confidence: likely
- Where: core/scripts/hayato-apt.sh:219-236, .github/workflows/release.yml:294-313
- Evidence:
```
if [ -n "$sign_homedir" ] && GNUPGHOME="$sign_homedir" gpg --batch --list-secret-keys | grep -q 'sec'; then ... clearsign ...; log "Signed APT metadata" fi
```
  (no else branch; `release.yml` runs `./core/scripts/hayato-apt.sh build-repo release-files` and goes on)
- Failure scenario: when the secret `HAYATO_APT_GPG_PRIVATE_KEY` is unset (forks, rotation, expired token) or the key is passphrase-protected (no `--pinentry-mode loopback`; the unsigned fallback is then silent for the first `gpg --list-secret-keys` and the clearsign failure kills the subshell with no message), CI publishes a release without `InRelease`/`Release.gpg`. Clients with the shipped `Signed-By` keyring then fail `apt update` with "repository is not signed", while the GitHub release looks healthy. `gpg --import ... >/dev/null 2>&1` also hides a bad key.
- Fix direction: `build-repo --require-signature` (used by CI) that dies when no `InRelease` was produced; stop silencing gpg stderr in CI. Rule: "a published release always carries InRelease".
- Verdict: CONFIRMED (Severity P1 -> P2) — no else/assert in build-repo and none in release.yml:294-330; but it needs the secret to be missing, and clients then fail apt update loudly (availability, not integrity).

### A-014 `disk_release` / `boot_release` glob `${disk}[0-9]*` also matches unrelated loop devices
- Severity: P2
- Confidence: likely
- Where: core/scripts/lib-cgpt.sh:45, core/boot/uefi.sh:54, core/boot/extlinux.sh:53
- Evidence:
```
for p in "$disk" "${disk}p"* "${disk}"[0-9]*; do
	... findmnt -rn -S "$p" ... die "$p is mounted"; swapoff "$p"
```
- Failure scenario: `make-image.sh` attaches the image to `/dev/loop1`. `/dev/loop1[0-9]*` matches `/dev/loop10`, `/dev/loop11`, `/dev/loop100`, i.e. other loop devices, typically snap/AppImage squashfs mounts on a developer host. `boot_release` then dies with "/dev/loop12 is mounted; unmount it first" for a device that has nothing to do with the image (intermittent depending on which loop number is free), and runs `swapoff` against unrelated devices.
- Fix direction: enumerate partitions with `lsblk -nrpo PATH "$disk"` (or `/sys/block/<disk>/*/dev`), not by name glob.

### A-015 uefi/extlinux backends lack the safety rails the AGENTS contract gives depthcharge (and the code is triplicated)
- Severity: P2
- Confidence: likely
- Where: core/boot/uefi.sh:11-62,76-96,189-200; core/boot/extlinux.sh:11-62,76-96,119-130; compare core/scripts/lib-cgpt.sh:131-203
- Evidence:
```
uefi.sh boot_layout_mount: mkfs.vfat/mkfs.ext4 straight away; no findmnt re-check after partx -a,
no PARTLABEL assertion, no `command -v mkfs.$BOOT_FS`; boot_update_running ignores RESUME= and TARGET_KERNEL_RELEASE.
```
- Failure scenario: `_uefi_ensure_part_node` and `_extlinux_ensure_part_node` are copies of `_ensure_part_node` (3 copies to keep in sync). On a desktop host, udisks2 auto-mounting the new partitions after `partx -a` makes `mkfs` fail after the GPT was already rewritten (the documented failure `lib-cgpt.sh` explains), and a wrong partition resolved by number is formatted with no label cross-check. Behaviour also diverges from depthcharge on `RESUME=yes|no` and on which kernel to boot (A-006). The contract says "same semantics", but only `boot_*` names are shared.
- Fix direction: move `ensure_part_node`, the mounted-partition re-check and the label check into one shared helper (lib-cgpt or a new `lib-disk.sh`), and write a contract test that runs the 7 functions against a fake backend for all three types.

### A-016 DTB selection semantics differ between kpart and uefi/extlinux
- Severity: P2
- Confidence: suspect
- Where: core/scripts/make-kpart.sh:~46 (`"$ROOTFS"/boot/dtbs/$DTB_GLOB.dtb`), core/boot/uefi.sh:173-178 (`find ... -path ".../dtbs/$deviceinfo_dtb" | head -n1`), core/boot/extlinux.sh:107-113
- Evidence:
```
asurada: deviceinfo_dtb="mediatek/mt8192-asurada*"   _template: deviceinfo_dtb="vendor/example-board*.dtb"
```
- Failure scenario: the kpart builder appends `.dtb` (so the template's `*.dtb` value becomes `*.dtb.dtb` and matches nothing), while uefi/extlinux use the value as is (the asurada-style value would match any file under the prefix). uefi takes the first `find` result (filesystem order) among several variants, so a board with two matching DTBs gets an arbitrary one; extlinux falls back to `FDTDIR`. A new `_template`-based board boots with the wrong or no DTB depending on the boot type.
- Fix direction: define one convention in `devices/AGENTS.md` (glob without extension) and normalise in `lib.sh` (strip a trailing `.dtb`); make uefi pick deterministically (`sort | head`).

### A-017 `dist_assert_clean` does not check the secrets the sanitizer claims to remove; deny-list can miss new state
- Severity: P2
- Confidence: likely
- Where: core/scripts/lib-dist.sh:152-190 (assert) vs :52-90 (excludes)
- Evidence:
```
asserts: *.nmconnection, *.lease, ssh_host_*, machine-id, hayato/installation, root/.ssh, debian-aarch64 cache, share/opencode
not asserted: opencode auth.json/service.json, ~/.claude*, ~/.codex, ~/.gemini, ~/.config/gh, ~/.netrc, ~/.git-credentials, shell history, /var/log/journal
```
- Failure scenario: the exclusion list (rsync) is the only protection for those paths and is a deny-list. A new credential directory (any app a user or the desktop adds under `~/.config`, `~/.local/share/keyrings`, `~/.mozilla`, Chromium profile, `/root/.config`) is shipped unless someone adds it. `/var/log/journal` is deleted by `dist_sanitize` after the copy, but is not in `DIST_EXCLUDES`, so its bytes remain in free blocks (the same leak class the header describes). Whether `~/.config/hayato`, Chromium or `/root/*` can hold tokens is lane D/G knowledge.
- Fix direction: add the missing paths to `dist_assert_clean`, add `/var/log/journal/` and `/root/.cache` `/root/.local` to `DIST_EXCLUDES`, and add an allowlist check: after the copy, list `/home/*` dotfiles and fail on anything not on a short allowlist. Also extend `tests/test-dist.sh` to assert each path.

### A-018 `dist_sanitize ""` / `dist_sanitize /` operates on the host
- Severity: P2
- Confidence: suspect
- Where: core/scripts/lib-dist.sh:97-100 (`_d="${1%/}"`, guard `[ -d "$_d/etc" ]`)
- Evidence:
```
_d="${1%/}"
[ -d "$_d/etc" ] || die ...
rm -rf "$_d/etc/NetworkManager/system-connections"      # no ${_d:?}
```
- Failure scenario: with `_d` empty (unset `MNT`, argument `/`), `$_d/etc` is `/etc`, the guard passes, and the first `rm -rf` deletes the host's Wi-Fi profiles; the later lines use `${_d:?}` and abort halfway. Callers today pass a work path, so this is defensive.
- Fix direction: `[ -n "$_d" ] && [ "$_d" != / ]` at the top, and `${_d:?}` on every rm. Same for `rm -rf "$ROOTFS"` in build-rootfs.sh (no check that `ROOTFS` is under `$WORK_DIR`; an inherited `ROOTFS=/` or `/home/x` is accepted).

### A-019 make-release stages and checksums stale packages left in OUTDIR
- Severity: P2
- Confidence: likely
- Where: core/scripts/make-release.sh:43-72
- Evidence:
```
cp -f "$_deb" "$OUTDIR/"      # nothing removes older *.deb
sha256sum "$(basename "$IMG").xz" *.deb ... >SHA256SUMS
```
- Failure scenario: `OUTDIR` defaults to `$WORK_DIR/release-<device>` and is reused. A previous version's `hayato-core_0.6.0-1hayato1_arm64.deb`, or `*.deb` for a kernel flavor the current device does not use, stays and is published with a valid-looking checksum (and then merged by release.yml's `prev-release` logic by package prefix).
- Fix direction: `rm -f "$OUTDIR"/*.deb "$OUTDIR"/SHA256SUMS "$OUTDIR/$DEVICE.img.xz"` before staging, or use a fresh `mktemp -d`.

### A-020 install-emmc clones build state and caches the backup deliberately excludes
- Severity: P2
- Confidence: likely
- Where: core/scripts/install-emmc.sh:64-71 vs core/scripts/backup-system.sh:62-76
- Evidence:
```
--exclude="$MNT" --exclude="$WORK_DIR"    # WORK_DIR = $BUILD_ROOT/work only
```
- Failure scenario: on a machine where images were built (the developer case), `~/.cache/debian-aarch64/src` (kernel tarballs, GBs), `~/.cache/debian-aarch64/wifi` (exported PSK profiles) and every `~/.cache/*` are copied to the eMMC. The backup script excludes `./home/*/.cache` for exactly this reason. Mounts under `/home` (fuse `~/.cache/doc`, gvfs) are crossed too because there is no `-x`; rsync reports errors and exits 23, which `set -e` turns into an aborted install with the target mounted (A-007).
- Fix direction: reuse the backup EXCLUDES list (single shared constant), exclude `$BUILD_ROOT`, and add `--one-file-system` plus an explicit `/boot` second pass (the two-pass pattern `sync_rootfs_to_mount` already implements).

### A-021 install-emmc / write-sd wrong-disk guard is a name-pattern comparison
- Severity: P2
- Confidence: suspect
- Where: core/scripts/install-emmc.sh:36-39, core/scripts/write-sd.sh:25-45
- Evidence:
```
ROOT_SRC="$(findmnt -n -o SOURCE /)"
case "$ROOT_SRC" in "$BLOCK"|"$BLOCK"p*|"$BLOCK"[0-9]*) die ...
```
- Failure scenario: the guard only works when `findmnt` returns a `/dev/<disk>pN` path. A root given as `/dev/root`, a `/dev/mapper/*` device or a by-uuid symlink skips the check, and `BLOCK` (default `/dev/mmcblk0`, the internal eMMC) is then partitioned while the system runs from it. On the observed system (`/dev/mmcblk0p3`) it works. The same `[0-9]*` glob problem as A-014 applies (`/dev/mmcblk1` vs `mmcblk10`).
- Fix direction: compare `lsblk -no PKNAME "$ROOT_SRC"` (resolved with `readlink -f`) with `basename "$BLOCK"`, as `restore-system.sh` does for the backup disk.

### A-022 Restore verifies the backup but cannot prove the written kernel partition
- Severity: P2
- Confidence: likely
- Where: core/scripts/restore-system.sh:229-234 (and `kpart_verify` at 313)
- Evidence:
```
dd if="$KPART_IMG" of="$KPART_PART" bs=1M conv=fsync 2>/dev/null
...
kpart_verify "$KPART_PART"      # only after the whole root is unpacked
```
- Failure scenario: a bad kpart write is detected only after the slow root unpack; `kpart_verify` reads the partition, which is larger than the image, so it relies on futility accepting trailing bytes. If it fails, the restore dies with `$MNT` mounted (A-007) and the eMMC half-restored. Round-trip itself is otherwise consistent: GPT dump size check, UUID reuse from the archived fstab, `--numeric-owner`/ACL/xattr flags match between `backup-system.sh` and `restore-system.sh`, the efi tar is handled, and `DEEP=yes` compares both archives.
- Fix direction: verify straight after the `dd` with `cmp -n`, and keep a trap for the mounts. Add a loop-device round-trip test (backup tar -> restore tar -> `tar -d`), which does not exist.

### A-023 hayato-core .deb has no dependency metadata and no conffiles
- Severity: P2
- Confidence: suspect
- Where: core/scripts/build-core-deb.sh:150-163 (control), :54-92 (files under /etc)
- Evidence:
```
Package: hayato-core ... Priority: required   (no Depends/Recommends, no DEBIAN/conffiles)
```
- Failure scenario: `hayato-core` ships scripts that need `rsync`, `parted`, `dosfstools`, `cgpt`/`vboot-kernel-utils` (futility), `depthcharge-tools`, `e2fsprogs`, but declares none, so `apt autoremove` and the `hayato-apt upgrade-from-github` path on a trimmed system can remove or never install them. Files in `/etc` (zram, sysctl, udev, initramfs conf, hooks) are not marked conffiles, so apt neither asks nor keeps local edits (install-core.sh passes `--force-confnew`, so this is by design for hooks but not for sysctl/zram tuning a user changed). Recent openssh-client case shows `--no-install-recommends` gaps are real here.
- Fix direction: add `Depends: rsync, e2fsprogs, dosfstools, parted, kmod, initramfs-tools` and `Recommends` for the depthcharge tools; list user-tunable files in `DEBIAN/conffiles`. Check packages/*.list against every `command -v`/binary the scripts call (`cgpt`, `futility`, `depthchargectl`, `partx`, `sgdisk`, `pigz`, `gpgv`, `gh`).

### A-024 Backup of secrets onto exFAT with no permissions or encryption
- Severity: P2
- Confidence: suspect
- Where: core/scripts/backup-system.sh:78-116, 171-180 (README text)
- Evidence:
```
EXCLUDES: .cache .codex Tools go/pkg ...   (no ssh keys, no NetworkManager profiles, no tokens excluded)
```
- Failure scenario: the rootfs tar contains `/etc/NetworkManager/system-connections` (PSKs), `/etc/ssh/ssh_host_*`, `~/.ssh`, `~/.local/share/opencode` (sign-ins; the comment says to carry them), written to an exFAT disk that has no Unix permissions and is readable by any host. A lost backup disk exposes all credentials; the tar is not encrypted and the README does not mention it.
- Fix direction: `umask 077` for the tar files, an optional `BACKUP_ENCRYPT=gpg` pass, and a README warning. Handoff to G.

### A-025 Test suite gaps in the risky branches
- Severity: P2
- Confidence: confirmed
- Where: core/tests/ (run.sh runs lib, dist, cgpt, wifi, apt only)
- Evidence:
```
grep -n "uefi\|extlinux\|boot_install\|boot_update" tests/*.sh  -> only device-selection cases in test-lib.sh
```
- Failure scenario: nothing executes `uefi`/`extlinux` `boot_install` (A-001 passes the suite), the `zz-hayato-boot` hook (stamp, chroot guard, failure path), `install-kpart.sh` (guard logic, A-002), `backup-system.sh`/`restore-system.sh` (round trip, UUID parsing, `ORIG_TOTAL`), `install-emmc.sh`, `hayato-apt` signing and the `gpgv` path (A-012/A-013), or `dist_assert_clean` negative cases for opencode credentials. `test-apt.sh` asserts the build-repo output only without a key. CI (`core.yml`) additionally sources the backends with mock devices but never calls `boot_install`.
- Fix direction: add a fake-rootfs `boot_install` test for uefi and extlinux (two consecutive runs, checks `hayato-prev.conf` target exists), a signed `build-repo` + tampered-deb `upgrade-from-github` test with a throwaway key, a tar round-trip test for restore parsing, and a hook test in a temp root. Rule for AGENTS.md Tests section: "each boot backend has a `boot_install` witness".

---

Counts: P0 0, P1 4 (A-001, 003, 006, 012), P2 21; 25 findings total. (Verifier pass: 10 P1s checked, 7 CONFIRMED, 3 PLAUSIBLE, 0 REFUTED; A-002, 004, 007, 008, 009, 013 downgraded P1 -> P2.)

Verified-OK (checked, no finding): sync_rootfs_to_mount two-pass + ESP exclude; GPT/partition label assertions in depthcharge; `disk_release` mounted/udisks refusal; restore size/UUID/`cmp` GPT proof; build-rootfs mount cleanup before `rm -rf` (documented host-/dev incident); opencode keep/strip rule matches AGENTS; `make-image.sh` trap; `install-kpart.sh` kern_guid + `cgpt show` "ChromeOS kernel" guard and chroot check; `ssh` disabled by default with host keys excluded and regenerated.

handoff: G security — shipped default `brunux/debian` + `NOPASSWD:ALL` sudo becomes remote root as soon as ssh is enabled from Settings (documented, but confirm Settings forces a password change); A-012 (release assets installed as root without a signed chain); A-013 key handling; A-024 backups hold PSKs/ssh keys on exFAT.
handoff: D leaks/runtime — A-004/A-005 (hook runs as root without HOME, 128 MiB backups per sync) and whether `~/.config/hayato`, Chromium profile or `/root/*` can hold tokens that `DIST_EXCLUDES` misses (A-017).
handoff: B devices — A-016: `deviceinfo_dtb` glob convention differs between kpart and uefi/extlinux (`_template` uses `*.dtb`, asurada/kukui use no extension); `_template` boards inherit it.
handoff: HI session/perf/DX/docs — A-009: `check-system.sh` as root prints about 15 bogus Session FAILs because the re-exec looks for `wayland-0`; `check-desktop.sh` should also refuse to run its session section as root.

# Fixlog: core-boot (R3 + R16), branch fix/audit-core-boot (hayato-core)

Commits: e5e6b06 (disk rails, traps, kpart read-back), b7216c1 (kernel sync, uefi slot, hook), d50d313 (tests + AGENTS.md).

A-001 | fixed | b7216c1 | uefi moves hayato-prev.conf only when the active kernel changes; repeated sync keeps it; prune spares both entries; stale slot dropped. Witness: test-boot "a double sync keeps..." (fails on the old uefi.sh, checked)
A-002 | fixed | e5e6b06,b7216c1 | kpart_write_verified (dd + flushbufs + cmp -n); install-kpart restores the backup on mismatch, then kpart_verify on the partition
A-003 | fixed | b7216c1 | hook moved to scripts/zz-hayato-boot (single source); failed sync warns, no stamp, exit 0. Witness: test-boot "a failing boot sync exits 0..."
A-004 | fixed | b7216c1 | `${HOME:-/root}`; root without SUDO_USER running from /usr/libexec/hayato uses BUILD_ROOT=/var/tmp/hayato
A-005 | fixed | b7216c1 | backups in /var/lib/hayato/kpart-backups (0700), newest 2 kept, identical write skipped
A-006 | fixed | b7216c1 | boot_newest_kernel shared by uefi/extlinux/install-kpart; hook syncs (and copies DTBs) only for the newest complete kernel. Witness: test-boot "-k all ordering..."
A-007 | fixed | e5e6b06 | EXIT traps for boot_layout_umount in write-sd, install-emmc; one cleanup trap in restore-system
A-008 | fixed | e5e6b06,b7216c1 | all three boot_layout_umount return umount status (sync first); make-image dies if still mounted
A-014 | fixed | e5e6b06 | disk_partitions enumerates via lsblk -nrpo PATH / sysfs; no name glob. Witness: loop1 vs loop10
A-015 | partial | e5e6b06,b7216c1 | shared lib-disk.sh (ensure_part_node, release, label + unmounted re-check, mkfs check) for all backends; RESUME parity; contract test checks the 7 functions + boot_install for uefi/extlinux, not a full fake run of layout_create/mount
A-016 | partial | b7216c1 | core normalises trailing .dtb and picks sorted first match; devices/AGENTS.md still documents `*.dtb` (both forms now work; devices lane may unify the wording)
A-018 | fixed | e5e6b06,b7216c1 | dist_sanitize refuses ""/"/"; build-rootfs refuses a ROOTFS not strictly inside WORK_DIR (behaviour change: a ROOTFS on another disk outside WORK_DIR is now refused)
A-021 | fixed | e5e6b06 | disk_holds_root (lsblk -s chain, sysfs MAJ:MIN fallback) in write-sd, install-emmc, restore; install-target guard compares kernel names
A-022 | partial | e5e6b06 | kpart read back right after dd, trap keeps mounts clean; no loop-device backup->restore round-trip test (needs root/loop)

## Commands
- `bash -n` on scripts/*.sh boot/*.sh tests/*.sh, `sh -n scripts/zz-hayato-boot`: clean
- `HAYATO_DEVICES_DIR=... HAYATO_DESKTOP_DIR=... taskset -c 4-7 bash tests/run.sh`: pass (apt 15, boot 66 new, cgpt 18, dist 46, lib 29, wifi 17; 0 failed)
- Old uefi.sh swapped back in temporarily: test-boot reports 4 failures (double-sync and stale-slot cases), confirming the witness
- core.yml "mock devices" block run locally: all backends OK
- build-core-deb.sh into scratch: .deb ships lib-disk.sh and both zz-hayato-boot hooks

## For CI / reviewers
- No Rust touched. shellcheck not available; CI shellcheck gate (if added) should cover scripts/lib-disk.sh and scripts/zz-hayato-boot (POSIX sh).
- Not exercised on hardware: install-kpart write/restore path, disk_holds_root on a real dm root, udisks/loop flows in make-image.
- Merge overlap: install-emmc.sh (A-020 package edits the rsync excludes) and lib-dist.sh (A-017 package) were touched on different lines.
- B-011 core side (orchestrator) | fixed | 453d1ae | build-rootfs.sh stages devices/_common then board files via stage_device_overlay; 4 new test-lib cases

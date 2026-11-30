# Fixlog: core-policy (hayato-core, branch fix/audit-core-policy)

Worktree: /home/brunux/Dev/Hayato/.worktrees/core-policy

| ID | Status | Commit | Note |
|---|---|---|---|
| G-017 | partial | 098a947, 17e4de3 | Core side done: live-only drop-in, install-emmc drops it, check-core probe, AGENTS rule. The Rust installer (identity.rs:330-336) still writes `99-<user>` NOPASSWD, which is package desk-installer's job. |
| G-018 | partial | 098a947, 17e4de3 | Core side done: install-emmc refuses an empty password or `debian` and sets the user's password; policy and threat model in core/AGENTS.md. Settings SSH warning and headless empty-password rejection are desk-installer's job. |
| A-009 | fixed | 3c15ccc | Root re-exec matches any `wayland-N` or `sway-ipc.*.sock`, exports WAYLAND_DISPLAY/SWAYSOCK. With no session it skips the desktop witness with one INFO line. |
| A-010 | fixed | 17e4de3 | The interface-name pin check uses `asroot grep` guarded by PRIV and says SKIP when it cannot read. On this host it now WARNs (a profile does pin it), where the old check said OK. |
| A-011 | fixed | 3c15ccc | Positional arguments are collected explicitly, and `--summary` is passed through the re-exec. |
| HI-004 | fixed | 17e4de3 | Cause: systemd.unit(5) says "Dependencies (After=, etc.) cannot be reset to an empty list". Fix: rootfs-setup and hayato-core ship the whole `/etc/systemd/system/systemd-user-sessions.service` without network.target and remove the old drop-in (the deb postinst removes it too). check-core probes `systemctl show -p After`. |
| HI-005 | partial | 17e4de3 | `openvpn.service` is disabled in rootfs-setup, and check-core warns if it is enabled with no config. `serial-getty@ttyS0` is generator-created from the board's `console=`, so it belongs to devices. udisks2/upower left bus-activated as they are. |
| HI-007 | fixed | 17e4de3 | Confirmed: libpam0g 1.7.0-8 contains the "/usr/lib/pam.d is not supported" string. rootfs-setup and the hayato-core postinst copy vendor-only services (systemd-user, polkit-1) to /etc/pam.d and keep existing files. check-core warns on leftovers. |

## Live-only sudoers drop-in contract (for package desk-installer)
- Path: `/etc/sudoers.d/90-hayato-live`, mode `0440`, owner root:root.
- Contents: comment lines, then exactly one rule: `%sudo ALL=(ALL) NOPASSWD:ALL`.
- Written only by `core/scripts/rootfs-setup.sh`, on the image build. No `99-<user>` file is written anymore.
- What an installer must do on the target:
  1. `rm -f <target>/etc/sudoers.d/90-hayato-live`.
  2. Also remove any `<target>/etc/sudoers.d/*` file whose only non-comment, non-blank line is that rule. This covers a legacy `99-<user>` from images before this fix. This is `drop_live_sudoers` in `lib.sh`.
  3. Write no NOPASSWD rule.
  4. Set the user's password, refusing an empty one or `debian` (`check_install_password`). Debian's `%sudo ALL=(ALL:ALL) ALL` in /etc/sudoers then applies.
- Witness: when `/etc/hayato/installation` exists, `check-core.sh` FAILs if `sudo -k -n true` succeeds (as root, it greps sudoers.d for the rule). On the live image it prints an INFO line.
- Fallback installer interface: `install-emmc.sh` now asks the password on the TTY before erasing. Without a TTY it reads the first line of `INSTALL_PASSWORD_FILE`, and it dies if it has neither. `INSTALL_USER` overrides the account (default: SUDO_USER, else uid 1000).

## Follow-ups / needs attention elsewhere
- desk-installer: identity.rs must stop writing `99-<user>` NOPASSWD and apply the contract above.
- desktop: many `sudo -n` callers (greeter config save, installer reboot, settings/ssh, pkg, swap, setup, ...) will fail on installed systems that need a password. They need pkexec/polkit or a prompt. Check the greeter.toml install and `systemctl ssh` paths first.
- Existing installed systems keep their old `99-<user>` NOPASSWD file. hayato-core's postinst does not migrate it, because users may not know their password. Needs decision: should an upgrade remove it? This host shows the case: check-core now FAILs here.
- desktop manual (05-system.md:214-225) still describes passwordless sudo on installed systems. It needs updating with the desk-installer change.
- devices: `serial-getty@ttyS0` (HI-005) comes from the board's `console=ttyS0`. It is the devices package's call.

## Commands run
- `bash -n` on lib.sh, install-emmc.sh, rootfs-setup.sh, build-core-deb.sh, check-core.sh, check-system.sh: OK.
- `HAYATO_DEVICES_DIR=... HAYATO_DESKTOP_DIR=... taskset -c 4-7 bash tests/run.sh`: core tests passed. Per suite: apt 15, cgpt 18, check-system 10 (new), dist 46, lib 36 (+7 sudo policy), policy 8 (new), wifi 17. 0 failures.
- `bash scripts/check-core.sh` on this host (read-only): the new probes fire as expected. FAIL passwordless sudo on an installed system (legacy 99-brunux), WARN PAM polkit-1/systemd-user, WARN interface-name pin, WARN user-sessions after network.target, WARN openvpn enabled.
- `check-system.sh` with a fake root `id` and an empty run dir: the Desktop section prints the single INFO skip line.

## CI must verify
- No Rust was changed.
- The user-sessions override and the PAM copies were not booted on hardware. Check on a fresh image: `systemd-analyze critical-chain greetd.service` no longer shows network.target, and the journal has no "pam.d is not supported" line.
- `install-emmc.sh` was not run (it is destructive). Its password prompt and the `chroot $MNT chpasswd` step need a manual test on hardware.

## Follow-up (owner decision round 2), commit e4d229d
| ID | Status | Commit | Note |
|---|---|---|---|
| G-017 (upgrade migration) | fixed | e4d229d | `scripts/migrate-live-sudoers.sh` (shipped in /usr/libexec/hayato/) runs from the hayato-core postinst. It does nothing unless `/etc/hayato/installation` exists, so the live image keeps 90-hayato-live. Otherwise it removes every sudoers.d file whose only rule is `%sudo ALL=(ALL) NOPASSWD:ALL` (legacy 99-<user> included). Safety rail: if a `sudo` member or the 99-<user> account has an unusable shadow hash (empty, `!`, `*`), it keeps the file and prints a WARN. Exit codes: 0 nothing to remove, 1 removed (or would remove), 2 kept. check-core uses `--dry-run`: 2 gives WARN, 1 gives FAIL. |
| G-018 (default-password marker) | fixed (core side) | e4d229d | `rootfs-setup.sh` writes `/etc/hayato/default-password` (root:root 0644, one comment line) when it sets USERPASS=debian, and removes it otherwise. `install-emmc.sh` removes it from the target. Documented in core/AGENTS.md beside the sudo policy. |

Desktop must, as part of package desk-installer:
- Delete `/etc/hayato/default-password` after a successful `chpasswd` in Settings' "Change password".
- Make sure the Rust installer does not copy the marker to the target. Remove it, or exclude it from the rsync.

Commands run for this follow-up:
- `bash -n scripts/*.sh`: OK.
- `bash tests/run.sh`: core tests passed. test-policy has 32 cases (+24: migration on an installed system, the live image, the four locked/empty hashes, --dry-run, the postinst call, the marker). 0 failures.
- `check-core.sh` on this host reports FAIL, as it should. `99-brunux` is still there, the account has a password, and the upgrade would remove the file.

CI must verify: no Rust was changed. The postinst migration has not been run on a real upgrade, so test `apt install ./hayato-core_*.deb` on an installed device.

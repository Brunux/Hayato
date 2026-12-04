# desk-installer fixlog (hayato-desktop, branch fix/audit-desk-installer)

ID | status | commit | note
---|---|---|---
C-001 | fixed | a14d338, 1483912 | `check_safety` (string prefix) removed. `preflight::running_disks` resolves `/`, `/boot`, `/boot/efi`, `kern_guid` from `/proc/self/mountinfo` major:minor through `/sys/dev/block` and `slaves/` (dm, md, loop `backing_file`, overlay layers, tmpfs layers skipped) and fails closed. Targets resolve to a whole disk (partition, dm/md/loop and missing node refused). TUI preflight, `--target`/`DEVICE_BLOCK`/`/dev/mmcblk0` fallback, `--clone` and the worker all call `check_machine_safety`. `release_target` reads every findmnt line. Fake-sysfs unit tests cover by-uuid, `/dev/root`, `unknown`, mapper, md, loop, overlay, btrfs/anonymous, `/boot`, kern_guid.
C-002 | fixed | a14d338 | `InstallConfig::validate_for_worker` (locale `[A-Za-z0-9_.@-]`, keymap `[A-Za-z0-9_-]`, timezone, full name, `/dev/` target) runs in the worker; the whole-disk check is in the sysfs target resolution.
C-003 | fixed | a14d338 | `validate_username_available` refuses names owned by another account or group (uid-1000 user and its group allowed), on the UI User step and in the worker before the first write.
C-012 | fixed | 0e89202 | `rewrite_home_prefix` uses `DirEntry::file_type` (no symlink following, start dir checked with `symlink_metadata`) with depth limit 32; test covers a loop and absolute links out of the tree.
C-013 | fixed | 1483912, 0e89202 | `ChrootBinds::detach` unmounts non-lazily and fails the install when busy; the lazy Drop fallbacks (binds, `MountedTarget`) report failures on stderr; `swapoff` runs only for active swaps in `/proc/swaps` and its failure aborts.
G-017 (desktop) | fixed | 0e89202 | The installer no longer writes `%sudo NOPASSWD`. `identity::drop_live_sudoers` removes `90-hayato-live` and any legacy drop-in whose only rule is the live rule (mirrors core-policy `drop_live_sudoers`), in Fresh and Clone mode.
G-018 (desktop) | fixed | a14d338, d811f44, 0e89202 | Fresh install requires a password, not `debian` (UI and worker). Marker contract `/etc/hayato/default-password` (`system::ssh::DEFAULT_PASSWORD_MARKER`): the installer removes it on the target after `chpasswd`, Settings > Change password removes it (`sudo -n rm -f`), and the SSH screen shows a Cancel-first `Confirm` (own-screen body, `SshMode` enum, phase `ssh.confirm-default-password`) before enabling. Documented in 05-system.md and AGENTS.md.

## Commands run
- No Rust toolchain on the host: nothing compiled, no `cargo test`, `fmt` or `clippy`.
- No shell scripts were touched (no `bash -n` needed). No Python touched.
- Checked by hand: removed `check_safety`/`parent_disk_name` have no remaining callers
  (`grep` over `src/` and `tests/`); `Preflight` struct is unchanged, so `tests/screens.rs`
  and the `ui.rs` mock still build; no checks grep the changed manual text.

## CI must verify
- `cargo fmt --all -- --check`: everything was formatted by hand. Run `cargo fmt` if it fails.
  The most likely diffs are in the new tests (`preflight.rs`, `identity.rs`, `ssh.rs`).
- `cargo clippy --workspace --all-targets -- -D warnings` and `cargo test -p hayato-cli`. New
  tests: preflight (11 sysfs/mountinfo tests), config (4), identity (4), disk (2), ssh (4).
- Riskiest change: `preflight.rs` `BlockResolver` (sysfs walk with `fs::canonicalize`,
  `&dyn Fn` source resolver, `Option::is_none_or`). It also needs one **hardware check** on
  MT8192: `hayato installer --check` from the SD card should report `ok` with target `mmcblk0`.
  From eMMC it should report `unsafe` (already booted from the target).

## Cross-repo dependencies and follow-ups
- Core must ship an empty, root-owned, 0644 `/etc/hayato/default-password` in the live image.
  core-policy does not ship it yet. Until it does, the SSH warning never shows.
- Core's `90-hayato-live` drop-in (core-policy worktree) is what the manual now describes. On
  older images the legacy `99-<user>` NOPASSWD drop-in is removed by the same rule.
- Core contract match (fixes/core-policy.md): `drop_live_sudoers` removes `90-hayato-live` and
  every `sudoers.d` file whose only non-comment, non-blank line is `%sudo ALL=(ALL) NOPASSWD:ALL`
  (Rust trims each line, while core compares exactly; whitespace variants aside, they agree). The
  password must be non-empty and not `debian` (UI `validate_password` and worker
  `validate_worker_password`). Debian's `%sudo ALL=(ALL:ALL) ALL` then applies, and the user
  keeps `sudo` membership (useradd `-G sudo`, or the renamed live user).
- `sudo -n` audit (round-2 hybrid owner decision, implemented elsewhere): the installer writes
  nothing to the target that calls `sudo -n`. Its own `sudo -n` uses run only in the live session:
  `ui.rs` `start_worker` (`sudo -n setsid ... installer apply`) and the `sudo -n systemctl reboot`
  reboot fallback. If someone runs `hayato installer` on an installed system, the worker spawn
  fails with "Failed invoking sudo -n" unless a sudo ticket is cached. The desktop helpers that
  rely on `sudo -n` on an installed system (system/mod.rs `sudo()`, so the SSH enable/disable,
  Settings > Change password and its marker removal, greeter config save, pkg/format/swap/backup)
  belong to the hybrid-privilege package.
- A `passwd` change made in a terminal leaves the marker in place (a stale warning only).
  A PAM hook in core could remove it.

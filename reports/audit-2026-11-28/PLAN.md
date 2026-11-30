# Audit 2026-11-28: plan for what is still open

The first fix round merged on 2026-11-29: hayato-core#6, hayato-devices#3, hayato-desktop#52
and Hayato#59. It fixed 123 findings; CI is green, including fmt, clippy `-D warnings` and every
Rust test. This plan covers everything that round left open. The findings are in [REPORT.md](REPORT.md)
and the lane files; what each package did is in [fixes/](fixes/).

Every item ships as one PR in its owning repo with the three witnesses: a test or check probe, a
manual page, and an `AGENTS.md` rule. 🎨 marks items that need the UI/UX Design Gate first. ❓ marks
items that need an owner decision before work starts.

## Wave A: verify the merged fixes on hardware (blocks the release)

CI cannot see any of these. Run them on google-asurada (and kukui where noted), then record the
result in `reports/`.

| # | Check | Covers | How |
|---|---|---|---|
| A1 | Image build end to end | A-003/A-006 hook staging, B-011 `_common` overlay, R5 live drop-in, `/etc/hayato/default-password` | `DEVICE=google-asurada ./build.sh release`; boot the image; `check-system.sh` |
| A2 | Rust installer safety | C-001 | `hayato installer --check` reports ok when booted from SD and unsafe when booted from eMMC |
| A3 | Install, then sudo | G-017, G-018, R5 | install from the live image; `sudo -n true` fails; the password prompt asks once per window, Esc cancels, the window repaints; Settings > Change password removes the marker |
| A4 | Fallback installer | A-007, G-017 | `install-emmc.sh` on a spare card: password prompt, no NOPASSWD file on the target |
| A5 | Kernel upgrade | A-001, A-002, A-003, A-006 | `apt install` a newer kernel twice; the kpart read-back passes; the previous kernel stays bootable (uefi on a VM) |
| A6 | Upgrade migration | R5 round 2 | upgrade hayato-core on an installed system: `99-<user>` is removed when the account has a password and kept with a WARN when it has none |
| A7 | Battery patch | B-001 | build the kernel; charger plugged in, no touchpad lag; `upower -d` values still update |
| A8 | Idle cost | HI-001, HI-002, D-005 | `check-desktop.sh`: gamepad under 25 wakeups in 5 s; sway shm fds stay under 200 after an hour |
| A9 | Phone pairing | G-001, G-004, G-005 | Connect web pairing (codes match, Deny works) and a KDE Connect phone |
| A10 | Resume and hotplug | B-013, HI-017, G-021 | suspend/resume with the DP hook; plug a monitor; the hotplug card appears through `swaymsg exec` |
| A11 | Signed upgrade path | A-012, A-013 | `hayato-apt upgrade-from-github` against a signed release, then against a tampered `.deb` (must refuse) |

## Wave B: finish the open findings

### hayato-core
| Item | Findings | Work |
|---|---|---|
| B-core-1 | A-020 | `install-emmc.sh` reuses the backup EXCLUDES, excludes `$BUILD_ROOT`, rsyncs with `--one-file-system` plus a `/boot` pass |
| B-core-2 | A-015, A-022, A-025 | full fake-layout runs of `boot_layout_create`/`mount` for uefi/extlinux; a backup→restore loop round-trip test (CI with loop devices) |
| B-core-3 | A-017 | make the shipped-home allowlist check fail instead of warn, after one release of warnings |
| B-core-4 | HI-009 | `check-system.sh` journal count whitelists WirePlumber's "Failed to get percentage from UPower" |
| B-core-5 ❓ | A-024 | built-in backup encryption: `BACKUP_ENCRYPT=gpg`, and how the passphrase is asked |
| B-core-6 | A-023 | review the five new conffiles across one upgrade (with A6) |

### hayato-devices
| Item | Findings | Work |
|---|---|---|
| B-dev-1 | B-004, B-008, B-015 | hardware-backed follow-ups: why `GENPD_FLAG_NO_STAY_ON` is needed, a keyd grab probe, the anx7625 i2c errors at boot |
| B-dev-2 | HI-005 | `serial-getty@ttyS0` comes from the board's `console=`; drop it from boards with no serial console |
| B-dev-3 | EF-021, A-016 | stale keyd comments (rofi-files, inert `[main] f1..f10`); document both `.dtb` glob forms |
| B-dev-4 | G-021 | sandbox `hayato-irq-balance.service` like the desktop oneshots |

### hayato-desktop
| Item | Findings | Work |
|---|---|---|
| B-desk-1 | G-003 | enforce the per-device Connect capabilities that are stored today (input, run command, files) |
| B-desk-2 | EF-018 | fold Software `search_focused` and Learn `filtering` into their phase enums through one `set_phase` (now safe: CI compiles) |
| B-desk-3 | C-011 | Filer cross-device move keeps xattrs and ownership where permitted |
| B-desk-4 | C-015 | the gamepad pid lock and the installer temp dir use `runtime_dir()` |
| B-desk-5 | EF-020 | rename `00-logo-key.conf` so the `config.d` glob stops reading it twice (update `keys.rs`) |
| B-desk-6 | HI-025 | a snapshot test that renders with a different `VERSION`, so a version bump can never break snapshots |

### Umbrella and DX
| Item | Findings | Work |
|---|---|---|
| B-dx-1 | HI-026 | apply the sub-repo `AGENTS.md` drift corrections listed in [fixes/umbrella-dx.md](fixes/umbrella-dx.md); add a `check-agents` script that greps each claimed path |
| B-dx-2 | HI-030 | `CONTRIBUTING.md` and `./build.sh check-dev` (fmt, clippy, tests, validate, shellcheck) |
| B-dx-3 ❓ | HI-024 | pin the toolchain (`rust-toolchain.toml` plus `rust-version`) and decide whether CI runs in a `debian:forky` container |
| B-dx-4 | — | dev host: install `cargo`, `rustc`, `shellcheck` and `gcc` on the MT8192, so fixes compile before they reach CI |

## Wave C: tool reorganization (IA) and deferred design items

The design is [tools/IA-proposal.md](tools/IA-proposal.md), with the owner decisions recorded there.
Items absorbed from the audit are listed against the R-item that owns them.

| Order | Item | Also closes | Notes |
|---|---|---|---|
| 1 | **R20** one search over all 82 tools, tabs, Settings rows, apps and themes | the "42 tools reachable only from the CLI" finding | P0; `menu --rows --all` feeds R14 |
| 2 | **R22** one plain name per tool | EF-010 | owner decision: plain names, brands as keywords |
| 3 | **R21** curated root menu (16 rows + adaptive slot) | | needs R20 |
| 4 | **R23** 🎨 Help hub + `?` overlay | EF-009 | type-to-filter guard |
| 5 | **R24** 🎨 Capture hub | | |
| 6 | **R25** 🎨 Share hub + Phone tab | G-010 (fingerprint in the picker) | Connect folds in (owner decision) |
| 7 | **R26** 🎨 Files hub (TUI = Files, GTK = Filer) | | owner decision |
| 8 | **R27** global key cleanup (9 chords freed) | | freed chords stay unbound one release |
| 9 | **R28** 🎨 Waybar click contract | HI-002 (CSS spinner), EF-019 ❓ (right-click semantics) | |
| 10 | **R29–R32** Agents hub, Software absorbs Packages, Activity/Music/Games tabs, manual 01–12 | EF-013 🎨 (EmptyState helper), EF-017 🎨 (in-game toast) | |
| 11 | **R33** gamepad reaches every action | EF-015 ❓ (which button sends Tab/Space) | |

## Wave D: release

1. Wave A passes on hardware.
2. Bump `VERSION`, `core/VERSION`, `desktop/VERSION` and `devices/VERSION` together (v0.7.1 for the fixes alone, v0.8.0 if Wave C's R20–R22 land first).
3. `docs/releases/vX.Y.Z.md`, including a security section that names the fixed classes (default sudo policy, unsigned upgrade path, Connect pairing, LAN exposure) and tells v0.7.0 users to upgrade.
4. Tag; the hybrid release matrix builds the four images and publishes to Cloudsmith with the new signed-metadata gate.

## Decisions still open
| ❓ | Question | Recommendation |
|---|---|---|
| A-024 | Should backups encrypt by default? | opt-in `BACKUP_ENCRYPT=gpg` with a passphrase prompt, not the default |
| EF-019 | What does a right-click on a bar module do? | the module's one quick action (stop, disconnect, mute); settings stay on left-click |
| EF-015 | Which pad button sends Tab and Space? | R1 = Tab (row actions), Square = Space |
| HI-024 | Should the toolchain be pinned? | pin stable in `rust-toolchain.toml`; keep the CI runner, no container |
| Wave D | Which version? | v0.7.1 now for the security fixes; the IA work goes in v0.8.0 |

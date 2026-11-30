# Hayato production-readiness audit: 2026-11-28

Scope: umbrella `Hayato` @ `dd42449` with `core` @ `2f8c896` (unpushed), `desktop` @ `e0a05ae`
and `devices` @ `1c0c3d1`. The audit was read-only and ran on a live `google-asurada` (MT8192,
kernel `7.2.7-mt81`) inside the owner's Sway session. It used seven lanes; each lane's file holds
the full evidence. Every P0/P1 was then checked by an agent (or by the orchestrator) that did not
write it, with the instruction to refute it.

| Lane | File | Findings | P1 after verification |
|---|---|---|---|
| A Core OS & boot | [A-core.md](A-core.md) | 25 | 4 |
| B Devices & kernel | [B-devices.md](B-devices.md) | 15 | 1 |
| C Rust correctness | [C-rust.md](C-rust.md) | 15 | 1 |
| D Resources, leaks & live runtime | [D-leaks-runtime.md](D-leaks-runtime.md) | 10 | 3 |
| EF UI/UX & navigation | [EF-ux-nav.md](EF-ux-nav.md) | 21 | 3 (1 duplicate) |
| G Security & privacy | [G-security.md](G-security.md) | 25 | 5 |
| HI Session, perf, DX & docs | [HI-session-dx.md](HI-session-dx.md) | 30 | 3 (+HI-029 merged into D-010) |
| **Total** | | **141** | **20 distinct** |

**P0: none.** No finding is a demonstrated brick or data loss on the default path. Three P1s sit
one condition away from that, and they lead the risk list below.

## 1. Executive summary

Hayato is in better shape than its finding count suggests. The negative results are strong:
- No Alt bindings inside any window, no raw colours outside `design.rs`, and no Sway chord
  collisions.
- The asurada and kukui keyd maps are consistent.
- Share and Connect tear down every listener on exit, and no TUI left an orphan process, a
  null-sink or a stale socket after closing.
- Opening and closing a TUI 10× did not make the session daemons grow.
- Theme switch, resume and pad hotplug showed no defect.
- The live kernel config matches the repo, and all shell suites pass. CI is green, and
  `clippy -D warnings` is clean.

What stands between Hayato and a production-grade distro:
1. **It still assumes it is the author's machine.** 47 to 49 shipped files hard-code
   `/home/brunux`, night light uses the author's coordinates, and images ship `debian:debian`
   with passwordless sudo.
2. **Two paths that run as root need integrity checks.** The installer's "is this the running
   disk?" check is a string prefix that fails open, and `upgrade-from-github` installs `.deb`s
   as root, trusting only a checksum file downloaded alongside them.
3. **Kernel upgrade sync has ordering and idempotency bugs** in the UEFI rollback and the
   depthcharge kpart.
4. **The network features trust too early.** On Connect, an unverified LAN host can unpair a
   trusted device, and the SAS gives no protection against a MITM. Cassette advertises a Spotify
   Connect receiver on the LAN before anyone logs in, and stays resident after Esc.
5. **The witnesses have drifted from the product.** 6 of 9 `check-system` FAILs on this machine are stale
   probes, 7 of 16 sampled `AGENTS.md` claims no longer match the code, the welcome card names a
   key that is not bound, and the manual documents scratchpad keys that do not exist.

Verdict per repo:
- **core**: solid architecture with sharp edges in upgrade and error paths. 4 P1.
- **devices**: healthy. Mostly validation that cannot fail. 1 P1.
- **desktop**: richest surface with the most drift. Hard-coded home, network trust, idle cost and
  key contracts. 14 P1.
- **umbrella**: DX and release hygiene only. 0 P1.

## 2. Top 10 risks

| # | ID(s) | Risk | Repo |
|---|---|---|---|
| 1 | C-001 | The installer's running-disk check is a string prefix that fails open when root resolves to `/dev/mapper`, `/dev/root`, `overlay` or `unknown`: an install can target the disk it is running from | desktop |
| 2 | G-017, G-018, G-016 | Images ship `debian:debian` + `%sudo NOPASSWD:ALL`, also on installed systems. The Settings SSH toggle gives no warning, and the agent's MCP "read-only" tier is not a boundary when the shell has passwordless root | core + desktop |
| 3 | D-010 / HI-029 | `/home/brunux` hard-coded in 47–49 shipped files (system Sway config, 21 `.desktop` entries, screensaver, waybar): any other username loses screenshots, lock, brightness, night light and launcher entries | desktop |
| 4 | A-012 | `hayato-apt upgrade-from-github` checks the `.deb`s only against an unsigned `SHA256SUMS` from the same download, and skips GPG silently, before installing them as root | core |
| 5 | A-001, A-006, A-003 | Kernel upgrades: a second sync deletes the UEFI rollback kernel the "previous" entry still uses. `update-initramfs -k all` leaves the **oldest** kernel in the kpart. A hook failure leaves dpkg half-configured | core |
| 6 | G-001, G-004 | Connect: an unverified LAN host can unpair or kick a trusted KDE device by claiming its id. The SAS compares against a fingerprint the server supplies, so an active MITM can show matching codes | desktop |
| 7 | D-001, D-002 | Cassette advertises a Spotify Connect receiver (mDNS + `tcp *:43171`) at launch without login, and Esc only hides it into the scratchpad with the listeners up | desktop |
| 8 | HI-001 | `hayato gamepad` (resident) wakes about 125×/s and spawns `swaymsg get_tree` every second with no pad attached, measured live: about 86k spawns a day on a battery laptop | desktop |
| 9 | B-001 | The SBS cache patch makes one transient EIO permanent until reboot, so a battery property can freeze (documented trade-off, plausible) | devices |
| 10 | HI-011, EF-004, EF-012 | First-run UX: the welcome card advertises `Alt+Ctrl+K` (the real key is `Alt+/`). QR says `^C` copies but `Ctrl+C` closes the window. Setup draws raw `Dim` text that is unreadable on several themes | desktop |

Other P1s: HI-018 (night light hard-codes Guadalajara).

## 3. Cross-cutting themes

| Theme | IDs |
|---|---|
| **"It's the author's machine"** (paths, coordinates, credentials) | D-010, HI-029, HI-018, G-017, G-018, B-013 |
| **Root paths without integrity checks** | C-001, A-012, A-013, A-017, A-021, C-012, A-018 |
| **Kernel/boot sync idempotency & ordering** | A-001, A-002, A-003, A-005, A-006, A-016, A-022 |
| **Error-path cleanup in shell** | A-007, A-008, A-014, C-013 |
| **Trust before verification on the LAN** | G-001, G-002, G-003, G-004, G-005, G-007, G-010, G-013, D-001 |
| **Unbounded network input** | G-006, G-024, G-025, G-008, G-023 |
| **Non-atomic state & lossy config parsing** | C-004/G-009, C-005, C-006, C-007, C-008, C-011 |
| **Resident cost vs invariant 4** | HI-001, HI-002, HI-003, D-002, D-003, D-007, HI-006, HI-020 |
| **Key verb drift** (copy / refresh / quit / help) | EF-004, EF-005, EF-006, EF-007, EF-008, EF-009, EF-014, EF-016, EF-017 |
| **Witnesses that cannot fail or test the old product** | HI-010/EF-003, HI-012/EF-002, HI-013, HI-014, A-009, A-010, B-003, B-005, B-006, B-007, B-008, A-025 |
| **Docs drift** | HI-011, HI-021, HI-026, HI-027, HI-028, EF-020, EF-021, B-002, B-012 |
| **Dev host & CI reproducibility** | HI-022, HI-023, HI-024, HI-025, HI-030 |

## 4. Canonical keymap proposal

Lane EF's full table and the deviating screens are in [EF-ux-nav.md](EF-ux-nav.md#canonical-keymap-proposal).
The core contract it proposes, consistent with `desktop/AGENTS.md` §Navigation:

| Verb | Key | Today's deviations |
|---|---|---|
| Close / cancel | `Esc` (ladder), `Ctrl+C` hard close | Filer `Esc` does nothing (EF-016). Games web host needs `Ctrl+Q` (EF-017) |
| Copy | `Ctrl+Y` | QR `c`/`^C` hint (EF-004). Enter, bare `c` or `Ctrl+C` elsewhere (EF-006) |
| Share | `Ctrl+S` | Games uses `Ctrl+S` for sort (EF-005) |
| Refresh | `Ctrl+R` (or F5 in GTK) | restore, reset, reveal or folder in 4 screens (EF-007). Greeter reset and the VPN key reveal are the risky ones |
| Quit app (GTK) | `Ctrl+Q` | Wi-Fi uses `Ctrl+Q` for QR (EF-008) |
| Help | `?` everywhere | only Cassette has it (EF-009) |
| Row actions | `Tab` | unreachable from a gamepad (EF-015) |
| Hint notation | `Ctrl+X` | about 58 sites use `^X` (EF-014) |
| Keybindings overview | `Alt+/` | welcome card and README say `Alt+Ctrl+K` (HI-011) |

## 5. Fix roadmap

Each item is one PR in the owning repo and ships with three witnesses: a test or check, a manual
page and an `AGENTS.md` rule. Items marked 🎨 change a visual surface and go through the UI/UX
Design Gate first. Items marked ❓ need a product decision from you.

### Now: release blockers (all P1)
| PR | Repo | Findings | Witness |
|---|---|---|---|
| **R1 No hard-coded home** | desktop | D-010, HI-029 (+B-013 path) | test: no `/home/<user>` in the shipped tree. Use `$HOME`/`~` or `/usr/libexec` |
| **R2 Installer resolves the real root disk** | desktop | C-001, C-003, C-012 | unit tests for mapper/by-uuid/overlay/`unknown` → refuse |
| **R3 Kernel sync correctness** | core | A-001, A-003, A-006 (+A-002, A-005) | `tests/run.sh` cases: double sync keeps the previous kernel, `-k all` ordering, hook failure is non-fatal |
| **R4 Signed upgrade chain** | core | A-012, A-013 (+A-017, A-019) | fail closed without `gpgv`. CI asserts `InRelease` is signed |
| **R5 ❓ Default credentials & sudo policy** | core + desktop | G-017, G-018, G-016 | decision: force a password change on first login or ship no password. Use NOPASSWD only on the live image, or a narrow allowlist. Add an SSH-toggle warning 🎨 |
| **R6 🎨 Connect pairing trust** | desktop | G-001, G-004, G-005, G-002, G-003 | verify the cert before unpair, use a commitment-based SAS, enforce capabilities |
| **R7 🎨 Cassette receiver lifecycle** | desktop | D-001, D-002 | start the receiver only after opt-in or login. Make `Esc` vs `Q` explicit. Add a listener check to `check-desktop.sh` |
| **R8 Gamepad idle cost** | desktop | HI-001 | block on evdev/inotify and subscribe to Sway IPC window events. Check: under 5 wakeups/s with no pad |

### Next: P1 UX + high-value P2
| PR | Repo | Findings |
|---|---|---|
| R9 Key contract pass + keymap-collision test | desktop | HI-011, EF-004, EF-005–EF-009, EF-014, EF-016, EF-017, EF-020, EF-021, HI-012/EF-002 |
| R10 Contrast: no `ColorRole::Dim` outside `design.rs` | desktop | EF-012 (+EF-011, EF-013 🎨) |
| R11 🎨 Night-light location from timezone/Settings | desktop | HI-018 |
| R12 Atomic writes + `#[serde(default)]` on every store | desktop | C-004/G-009, C-005–C-008, C-011, C-015 |
| R13 Share/Connect input bounds | desktop | G-006–G-008, G-010–G-013, G-022–G-025 |
| R14 Witness refresh: checks that test today's product | desktop + core | HI-010, HI-013, HI-014, D-004, A-009–A-011 |
| R15 Waybar pollers → signals; lazy `apt list` | desktop | HI-002, HI-003, D-007 |
| R16 Shell error-path traps & disk guards | core | A-007, A-008, A-014, A-015, A-018, A-021 |
| R17 SBS cache clears on success | devices | B-001 |
| R18 Device deb: conffiles, Depends, keyd/initramfs refresh, system-sleep DP hook | devices | B-009, B-010, B-013 |
| R19 Validators that can fail | devices | B-003, B-005–B-008 |

### Later: P2 backlog
- **core:** A-016, A-020, A-022–A-025.
- **devices:** B-002, B-004, B-011, B-012, B-014, B-015.
- **desktop:** C-009, C-010, C-013, C-014, D-003, D-005, D-006, D-008, EF-010, EF-015, EF-018,
  EF-019, G-014, G-015, G-019–G-021, HI-004–HI-009, HI-017, HI-020.
- **umbrella DX (one PR):** HI-021–HI-028 and HI-030. Covers the README version, `git submodule init`,
  shellcheck in `00-deps.sh` and CI, Rust CI with `--locked` and caching, a tag-time Rust test
  gate, AGENTS drift and spec statuses.

## 6. New rules & automated checks

| Check / rule | Stops |
|---|---|
| `tests/no_home_paths.rs` (or a `check-desktop.sh` probe): no `/home/` literal in `uis/sway/files` | D-010 class |
| `colours.rs` also fails on `ColorRole::Dim` outside `design.rs` | EF-012 class |
| Keymap test: build the CSV from handlers and hints, fail on a hint with no handler, a verb bound to two keys, or `Ctrl+C` bound to anything | EF-004 to EF-008 |
| Resident-cost witness: `check-desktop.sh` samples context switches and child spawns for resident helpers over 10 s | HI-001, HI-002 |
| Listener witness: after a TUI exits, no new `ss -tulpn` entries; while idle, nothing on `0.0.0.0` | D-001, D-002 |
| `validate-devices.sh` runs `patch --dry-run` over each `series` | B-003 |
| shellcheck gate in all three repos' CI | A-007, A-008, A-014 |
| Release CI asserts signed `InRelease`; `hayato-apt` fails closed | A-012, A-013 |
| core `AGENTS.md`: record the sudo and default-password policy as an explicit decision | G-017, G-018 |
| desktop `AGENTS.md`: "LAN listeners start only on explicit user action and only while their window is visible" | D-001, G-001 |
| desktop `AGENTS.md`: "Every persisted store uses temp + fsync + rename and `#[serde(default)]`" | C-005 to C-007 |
| desktop `AGENTS.md`: "A check probes the installed product, not the repo checkout or an old menu layout" | HI-010, HI-013 |

## 7. Not covered

- **No Rust toolchain on the host.** This rules out pedantic clippy, Miri, valgrind, heaptrack and
  fuzzing. Rust results rely on CI (`clippy -D warnings`, `cargo test`, green at `e0a05ae`) plus
  static review.
- **No shellcheck.** Shell review was manual.
- **Only `google-asurada` was exercised live.** kukui, `arm64-uefi` and `arm64-extlinux` were
  reviewed statically. No image was built, flashed or installed, and no kernel upgrade was run.
- **Live desktop driving skipped some paths by design:** installer apply, power, recording,
  camera, VNC, Connect pairing and agent prompts.
- **Security is static** with read-only local checks. There was no network probing or penetration testing.
- **EF-012 contrast ratios** were computed by the lane, not measured on screen. Screen-reader and
  accessibility-bus support were not assessed beyond the AT-SPI warning (HI-008).
- **Pedantic lint classes** (casts, `must_use`) were not surveyed.

## 8. Register

Severity is after verification. Duplicates are listed once under their canonical ID: EF-001 →
HI-011, G-009 → C-004, EF-002 → HI-012, EF-003 → HI-010, D-009 → HI-016 (not a defect),
HI-029 → D-010.

| ID | Sev | Confidence | Title |
|---|---|---|---|
| [A-001](A-core.md) | P1 | confirmed | UEFI rollback kernel is pruned on any second sync of the same kernel |
| [A-003](A-core.md) | P1 | likely | zz-hayato-boot hook failure leaves dpkg half-configured |
| [A-006](A-core.md) | P1 | suspect | Hook writes the kpart for an older kernel when `update-initramfs -k all` runs |
| [A-012](A-core.md) | P1 | confirmed | `upgrade-from-github` has no authenticity chain (checksums come from the same download) |
| [B-001](B-devices.md) | P1 | suspect | SBS cache patch makes one transient EIO permanent until reboot |
| [C-001](C-rust.md) | P1 | likely | Installer safety check is a string-prefix test that fails open |
| [D-001](D-leaks-runtime.md) | P1 | confirmed | Cassette starts a LAN Spotify Connect receiver at launch, no login |
| [D-002](D-leaks-runtime.md) | P1 | confirmed | Cassette stays resident hidden in the scratchpad with listeners |
| [D-010](D-leaks-runtime.md) | P1 | confirmed | Hard-coded `/home/brunux` in shipped sway config |
| [EF-001](EF-ux-nav.md) | P1 | confirmed | Welcome window and README advertise Alt+Ctrl+K, which is not bound |
| [EF-004](EF-ux-nav.md) | P1 | confirmed | QR key bar says `c/^C copy payload` but Ctrl+C cancels; strip says ^Y |
| [EF-012](EF-ux-nav.md) | P1 | likely | Setup assistant (compact layout) draws raw Dim and Accent-on-Selection text; 1.0-2.2:1 on several themes |
| [G-001](G-security.md) | P1 | confirmed | Unauthenticated LAN host can unpair or kick a trusted KDE device |
| [G-004](G-security.md) | P1 | likely | SAS pairing gives no MITM protection: fingerprint "pinning" is checked against a value the server itself supplies |
| [G-016](G-security.md) | P1 | likely | MCP "read/propose-only" is not a boundary: agent runs as the user with passwordless root and no permission config |
| [G-017](G-security.md) | P1 | confirmed | `%sudo ALL=(ALL) NOPASSWD:ALL` is written on every install, live and installed |
| [G-018](G-security.md) | P1 | confirmed | Published images ship `debian:debian` with passwordless sudo; SSH toggle never warns |
| [HI-001](HI-session-dx.md) | P1 | confirmed | hayato gamepad spawns swaymsg every second with no pad attached |
| [HI-011](HI-session-dx.md) | P1 | confirmed | First-run welcome card and sway README advertise the wrong keybindings key |
| [HI-018](HI-session-dx.md) | P1 | confirmed | Sunset night light uses hard-coded Guadalajara coordinates |
| [HI-029](HI-session-dx.md) | P1 (→D-010) | confirmed | 49 tracked files hard-code `/home/brunux` while AGENTS says "No Hardcoded Paths" |
| [A-002](A-core.md) | P2 | confirmed | install-kpart post-write verification cannot fail |
| [A-004](A-core.md) | P2 | suspect | lib.sh aborts under `set -u` when HOME is unset (hook from systemd/unattended upgrades) |
| [A-005](A-core.md) | P2 | likely | Every boot sync leaves a 128 MiB kernel-partition backup, never pruned |
| [A-007](A-core.md) | P2 | confirmed | No error-path cleanup in write-sd.sh / install-emmc.sh / restore-system.sh |
| [A-008](A-core.md) | P2 | likely | `boot_layout_umount` swallows umount failure; release can be built from a still-mounted image |
| [A-009](A-core.md) | P2 | confirmed | check-system.sh as root never re-execs as the session user (cause of check-system-as-root.txt diff) |
| [A-010](A-core.md) | P2 | confirmed | Unprivileged check reports "no Wi-Fi profile pins interface-name" without being able to look |
| [A-011](A-core.md) | P2 | confirmed | `--summary` handling shifts the wrong argument and is lost on the root re-exec |
| [A-013](A-core.md) | P2 | likely | `build-repo` silently emits an unsigned repository; release has no signed-metadata assertion |
| [A-014](A-core.md) | P2 | likely | `disk_release` / `boot_release` glob `${disk}[0-9]*` also matches unrelated loop devices |
| [A-015](A-core.md) | P2 | likely | uefi/extlinux backends lack the safety rails the AGENTS contract gives depthcharge (and the code is triplicated) |
| [A-016](A-core.md) | P2 | suspect | DTB selection semantics differ between kpart and uefi/extlinux |
| [A-017](A-core.md) | P2 | likely | `dist_assert_clean` does not check the secrets the sanitizer claims to remove; deny-list can miss new state |
| [A-018](A-core.md) | P2 | suspect | `dist_sanitize ""` / `dist_sanitize /` operates on the host |
| [A-019](A-core.md) | P2 | likely | make-release stages and checksums stale packages left in OUTDIR |
| [A-020](A-core.md) | P2 | likely | install-emmc clones build state and caches the backup deliberately excludes |
| [A-021](A-core.md) | P2 | suspect | install-emmc / write-sd wrong-disk guard is a name-pattern comparison |
| [A-022](A-core.md) | P2 | likely | Restore verifies the backup but cannot prove the written kernel partition |
| [A-023](A-core.md) | P2 | suspect | hayato-core .deb has no dependency metadata and no conffiles |
| [A-024](A-core.md) | P2 | suspect | Backup of secrets onto exFAT with no permissions or encryption |
| [A-025](A-core.md) | P2 | confirmed | Test suite gaps in the risky branches |
| [B-002](B-devices.md) | P2 | confirmed | Five MT8186/corsola patches ship in the shared kernel but no board uses them; AGENTS.md says 8 patches, series has 10 |
| [B-003](B-devices.md) | P2 | confirmed | "Every patch must apply cleanly" is not enforced by validate-devices.sh or the tests |
| [B-004](B-devices.md) | P2 | suspect | mtk-pmdomain.patch sets GENPD_FLAG_NO_STAY_ON on every MediaTek power domain, undocumented |
| [B-005](B-devices.md) | P2 | confirmed | google-kukui kernel-tuning check reads /proc/config.gz, which is absent here, so the HZ assertion never runs |
| [B-006](B-devices.md) | P2 | confirmed | google-asurada config check inspects the first /boot/config-*, not the running kernel |
| [B-007](B-devices.md) | P2 | confirmed | asurada IRQ checks miss the eMMC controller and the irq-balance unit; shipped quirk is partly unwitnessed |
| [B-008](B-devices.md) | P2 | suspect | keyd [ids] exclusion hashes are not asserted, and the live journal cannot confirm them |
| [B-009](B-devices.md) | P2 | confirmed | hayato-device deb: /etc files are not conffiles; keyd and initramfs are never refreshed on upgrade |
| [B-010](B-devices.md) | P2 | likely | hayato-device deb declares no Depends for what its overlays need |
| [B-011](B-devices.md) | P2 | likely | Per-board duplication of generic quirks (keyd map, irq-balance, unit) and divergent tuning between boards |
| [B-012](B-devices.md) | P2 | confirmed | mediatek-mt81 defaults to THP=always while AGENTS.md lists THP=madvise as a shared OS requirement; only the cmdline compensates |
| [B-013](B-devices.md) | P2 | likely | DP resume hook depends on passwordless sudo and only runs from the swayidle after-resume chain |
| [B-014](B-devices.md) | P2 | likely | _template and AGENTS.md "6 steps" do not cover a monolithic-config board or a correct depthcharge deviceinfo |
| [B-015](B-devices.md) | P2 | suspect | anx7625 i2c write errors at every boot on the external-display bridge node |
| [C-002](C-rust.md) | P2 | likely | Worker re-validates only username and hostname, not the rest of the config |
| [C-003](C-rust.md) | P2 | likely | Installer: unknown/system usernames fail only after the full rsync |
| [C-004](C-rust.md) | P2 | confirmed | Connect sync upload truncates the existing file before the body is received |
| [C-005](C-rust.md) | P2 | confirmed | CassetteConfig has required fields: any old/partial/unknown value resets the whole config |
| [C-006](C-rust.md) | P2 | likely | Same "parse error -> defaults -> next save overwrites" pattern in other stores |
| [C-007](C-rust.md) | P2 | confirmed | Non-atomic writes of user state and config |
| [C-008](C-rust.md) | P2 | confirmed | `set_layout` reports success when persisting failed; wrong dir when XDG_CONFIG_HOME is empty |
| [C-009](C-rust.md) | P2 | likely | Menu `wrap()` loops forever on a wide character at width 1 |
| [C-010](C-rust.md) | P2 | confirmed | Calculator parser has no recursion limit |
| [C-011](C-rust.md) | P2 | likely | Filer cross-device move: no fsync, mtimes lost, FIFOs hang the copy |
| [C-012](C-rust.md) | P2 | suspect | Installer `rewrite_home_prefix` follows symlinks (cycle = stack overflow, escape = edits host files) |
| [C-013](C-rust.md) | P2 | suspect | ChrootBinds / `umount -lf` and cleanup ignore failures |
| [C-014](C-rust.md) | P2 | suspect | `std::env::set_var` called from a spawned thread (notify daemon) |
| [C-015](C-rust.md) | P2 | likely | Runtime-state fallbacks to shared `/tmp` and pid-lock TOCTOU |
| [D-003](D-leaks-runtime.md) | P2 | likely (st | Dropped `Child` handles in long-lived processes leave zombies |
| [D-004](D-leaks-runtime.md) | P2 | confirmed | Root-owned `hayato-*.XXXXXX` temp dirs left in /tmp by check-desktop.sh |
| [D-005](D-leaks-runtime.md) | P2 | suspect (g | sway RSS 136 MB -> 217 MB in 5 min, 355 held wl_shm pool fds |
| [D-006](D-leaks-runtime.md) | P2 | confirmed | Empty `$XDG_RUNTIME_DIR/hayato-connect` survives Connect exit |
| [D-007](D-leaks-runtime.md) | P2 | confirmed | Waybar polls three modules at 1-2 s via fork+exec |
| [D-008](D-leaks-runtime.md) | P2 | likely | `hayato menu lens` exits with no window when launched from a terminal |
| [D-009](D-leaks-runtime.md) | P2 | confirmed | `hayato mcp` x2 belong to `opencode serve`; EOF path is correct |
| [EF-002](EF-ux-nav.md) | P2 | confirmed | Manual 07 documents scratchpad keys that do not exist; check asserts the same stale keys |
| [EF-003](EF-ux-nav.md) | P2 | confirmed | Five check-system FAILs are a stale probe (`menu --rows` lists only the root), not missing rows |
| [EF-005](EF-ux-nav.md) | P2 | confirmed | Ctrl+S / Ctrl+F / Ctrl+R mean different verbs in Games vs the rest of the desktop |
| [EF-006](EF-ux-nav.md) | P2 | confirmed | "Copy" is Enter, Ctrl+Y, bare c or Ctrl+C depending on the screen (TUI and GTK) |
| [EF-007](EF-ux-nav.md) | P2 | confirmed | Ctrl+R is "refresh" in nine screens and restore/reset/reveal/folder in four |
| [EF-008](EF-ux-nav.md) | P2 | confirmed | Ctrl+Q is "QR code" in Wi-Fi but "quit" in Files and Games |
| [EF-009](EF-ux-nav.md) | P2 | confirmed | No in-window help key; `?` exists only in Cassette |
| [EF-010](EF-ux-nav.md) | P2 | confirmed | Header subtitles disagree with the menu rows that open them |
| [EF-011](EF-ux-nav.md) | P2 | confirmed | Card titles in ALL CAPS with `//` repeat the surface name (Cassette, Welcome, REC HUD) |
| [EF-013](EF-ux-nav.md) | P2 | confirmed | Empty/error states use five separators and two vocabularies |
| [EF-014](EF-ux-nav.md) | P2 | confirmed | Key-hint notation mixes `^X` (about 58 sites) and `Ctrl+X` (59 sites), sometimes on one screen |
| [EF-015](EF-ux-nav.md) | P2 | likely (co | gamepad: stale Alt comment, and no Tab/Space/Del so row actions are unreachable from the pad |
| [EF-016](EF-ux-nav.md) | P2 | suspect | Filer: Esc does nothing in the main view; a visible filter is cleared only while its entry has focus |
| [EF-017](EF-ux-nav.md) | P2 | suspect | Exit key of a game depends on the host (RetroArch Esc, web host Ctrl+Q) with no on-screen legend |
| [EF-018](EF-ux-nav.md) | P2 | suspect | Mode bools beside a phase/focus enum: Software `search_focused`, Learn `filtering` |
| [EF-019](EF-ux-nav.md) | P2 | confirmed | Waybar right-click semantics are inconsistent; two functions are bar-only |
| [EF-020](EF-ux-nav.md) | P2 | confirmed | `00-logo-key.conf` is included twice and the `$mod` comments contradict each other |
| [EF-021](EF-ux-nav.md) | P2 | confirmed | keyd comments still point to rofi-files and an inert `[main] f1..f10` block |
| [G-002](G-security.md) | P2 | likely | KDE pairing prompt can be spammed and the single pending slot held |
| [G-003](G-security.md) | P2 | confirmed | Per-device capability switches exist but are never enforced; KDE peers get input and runcommand |
| [G-005](G-security.md) | P2 | suspect | SAS is grindable: both nonces are attacker-chosen, no commitment, 20 bits |
| [G-006](G-security.md) | P2 | likely | Share/Connect uploads: no aggregate quota or connection cap; thread per socket (disk fill / DoS) |
| [G-007](G-security.md) | P2 | confirmed | Share session token travels in clear HTTP on all interfaces |
| [G-008](G-security.md) | P2 | likely | Folder-sync upload: symlink escape via final component or missing parent |
| [G-009](G-security.md) | P2 | confirmed | Folder-sync upload truncates then deletes the user's existing file on a failed transfer |
| [G-010](G-security.md) | P2 | confirmed | LocalSend push uses `curl -k` and ignores the announced fingerprint |
| [G-011](G-security.md) | P2 | confirmed | Device secret is accepted (and thus logged/leaked) in URL query strings |
| [G-012](G-security.md) | P2 | confirmed | Spotify tokens: argv exposure and create-then-chmod |
| [G-013](G-security.md) | P2 | confirmed | Spotify OAuth callback ignores `state`; `state` is a prefix of the PKCE verifier |
| [G-014](G-security.md) | P2 | likely | Prompt-injection surfaces reach the agent without provenance marking |
| [G-015](G-security.md) | P2 | likely | MCP `view_open` denylist is partial; open + screenshot is a path to model-visible secrets |
| [G-019](G-security.md) | P2 | likely | Connect/Spotify/trust state is not in the release sanitizer lists |
| [G-020](G-security.md) | P2 | suspect | Greeter runtime dir falls back to predictable /tmp path |
| [G-021](G-security.md) | P2 | confirmed | Root oneshot units are unsandboxed; automount mounts any USB filesystem even when the session is locked |
| [G-022](G-security.md) | P2 | suspect | `--url` and manifest payloads skip the http(s) scheme check before being put in an href |
| [G-023](G-security.md) | P2 | suspect | Share ZIP bundling follows symlinks and passes user paths without `--` |
| [G-024](G-security.md) | P2 | suspect | Connect TLS accept loop: unbounded threads and per-read timeouts |
| [G-025](G-security.md) | P2 | confirmed | KDE `receive_kde_payload` and Connect receive write straight into ~/Downloads with default perms |
| [HI-002](HI-session-dx.md) | P2 | confirmed | Eight Waybar pollers run at 1-10 s although they are signal-driven |
| [HI-003](HI-session-dx.md) | P2 | confirmed | `apt list --upgradable` runs at every Waybar start |
| [HI-004](HI-session-dx.md) | P2 | confirmed | Documented "greetd does not wait for NetworkManager" is not in effect |
| [HI-005](HI-session-dx.md) | P2 | likely | Boot critical chain: items that could be lazy or parallel |
| [HI-006](HI-session-dx.md) | P2 | confirmed | gnome-keyring runs twice and is outside the resident allowlist |
| [HI-007](HI-session-dx.md) | P2 | suspect | PAM "/usr/lib/pam.d is not supported" - user manager runs without its PAM stack |
| [HI-008](HI-session-dx.md) | P2 | confirmed | AT-SPI bus warning on every GTK/portal start |
| [HI-009](HI-session-dx.md) | P2 | likely | WirePlumber "Failed to get percentage from UPower" at session start |
| [HI-010](HI-session-dx.md) | P2 | confirmed | Menu reorganisation left four check-desktop.sh probes testing the old root menu |
| [HI-012](HI-session-dx.md) | P2 | confirmed | Scratchpad keys documented in the manual do not exist |
| [HI-013](HI-session-dx.md) | P2 | confirmed | Hotplug probe depends on the repo checkout, not the installed files |
| [HI-014](HI-session-dx.md) | P2 | likely | Fresh image has no active theme; the rule behind the FAIL is stale |
| [HI-015](HI-session-dx.md) | P2 | suspect (l | ~/Games not created on this host |
| [HI-016](HI-session-dx.md) | P2 | suspect | Two long-lived `hayato mcp` processes belong to opencode, not to the session |
| [HI-017](HI-session-dx.md) | P2 | suspect | Display-hotplug oneshot drops a second plug while the card waits |
| [HI-019](HI-session-dx.md) | P2 | confirmed | Theme-switch / resume / USB pad paths: no defect found |
| [HI-020](HI-session-dx.md) | P2 | confirmed | Resident set is larger than invariant 4 states |
| [HI-021](HI-session-dx.md) | P2 | confirmed | VERSION drift: README 0.6.0, devices hard-codes 0.6.0, no devices/VERSION |
| [HI-022](HI-session-dx.md) | P2 | confirmed | Submodules appear uninitialised and the umbrella is dirty |
| [HI-023](HI-session-dx.md) | P2 | confirmed | No shellcheck anywhere (host, deps script, CI) |
| [HI-024](HI-session-dx.md) | P2 | confirmed | Rust CI is not reproducible and not cached |
| [HI-025](HI-session-dx.md) | P2 | confirmed | Release/tag has no Rust test gate; the cee34ca failure class can recur |
| [HI-026](HI-session-dx.md) | P2 | confirmed | Doc drift sample: 16 AGENTS.md claims checked, 7 drifted |
| [HI-027](HI-session-dx.md) | P2 | confirmed | Hayato Connect ships with a "Draft (pre-implementation)" spec outside the spec CI |
| [HI-028](HI-session-dx.md) | P2 | likely | Spec index: most specs read "in progress" for shipped work |
| [HI-030](HI-session-dx.md) | P2 | likely | Onboarding blockers for a new contributor following README |

## Owner decisions (2026-11-28)
- Naming: plain names everywhere (menu, header, .desktop, manual); brand names (Cassette, Lens, Studio, Connect) stay as search keywords and CLI aliases.
- Files: the TUI (`hayato menu files`) is **Files**; the GTK `hayato-filer` window is **Filer**.
- Connect folds into the Share hub as a **Phone** tab, only after R6 and R13 land.
- R5 sudo policy: passwordless sudo on the **live image only**; the installer sets the user's own password with normal (password-required) sudo; Settings warns before enabling SSH while the default password is set.
- Defaults accepted: Search key opens the Menu; freed chords stay unbound for one release; tablet 80x24 scrolls now, tiles in P2.

## Owner decisions, round 2 (2026-11-29)
- Privileged actions on installed systems (password sudo): **hybrid**. Suspend, hibernate and reboot use plain `systemctl` (logind lets the active local user, no sudo). Other actions try `sudo -n` first, then one shared in-window password prompt (`sudo -S`, cached for sudo's timeout). The prompt is a new widget, so the UI/UX gate applies.
- Existing installs: a hayato-core upgrade **removes** the old per-user `99-<user>` NOPASSWD file. Safety rail: keep it, and WARN, when that account has no usable password (locked or empty), so nobody loses sudo.
- B-002: keep the MT8186/corsola patches and document why; fix the patch count in devices/AGENTS.md.
- B-011: refactor generic per-board quirks into a shared overlay **now**.

## Owner decisions, round 3 (2026-11-29)
- G-004: the one-time QR token (10-min TTL, scanned in person) plus the commitment-based SAS is the web-pairing boundary; KDE Connect's mutual cert pinning is the strong path. Documented, not further mitigated.
- G-007: Share stays HTTP (LAN IP only, 5-min token-scoped sessions); trade-off documented.
- D-001: once paired, Cassette advertises Spotify Connect whenever its window is open (the shipped behaviour).
- EF-009 (`?` overlay), HI-002 (CSS busy spinner), G-010 (fingerprint in the LocalSend picker) and EF-015 (gamepad Tab/Space) are folded into the IA wave: R23, R28, R25 and R33, each designed first.
- Privilege prompt (Q1–Q4): poweroff uses plain systemctl; sudo's default cache; hostname/tz/locale use sudo plus the prompt; Change password uses `sudo chpasswd` behind the prompt and then removes `/etc/hayato/default-password`.
- core-release keyring: the Cloudsmith key shares the release keyring (both are the project's keys); noted, not split.

# Fixlog: desk-resident (hayato-desktop, branch fix/audit-desk-resident)

Worktree: /home/brunux/Dev/Hayato/.worktrees/desk-resident. Roadmap R7, R8, R15 + resident backlog.

| ID | Status | Commit | Note |
|---|---|---|---|
| HI-001 | fixed | c0f116d, 1561342 | gamepad blocks in poll(2) on pad fds + one inotify fd (/dev/input, pad.json dir); timer only for stick repeat; get_tree only when a pad event sends a key (cached 1 s). Probe: <25 voluntary switches / 5 s with no joystick |
| D-001 | fixed | 2255056, f7ff6c7 | librespot Zeroconf (mDNS + TCP on all ifaces) starts only when receiver credentials exist or on This Device pick (PairOAuth); stops on log out. Probe: running Cassette without creds holds no socket |
| D-001 (setting) | needs-decision | - | Should the LAN advert keep running while paired, or only while the device picker is open / until playback starts? Default-safe behaviour implemented, no new setting added |
| D-002 | fixed | 2255056 | Esc still hides (documented in 09-music.md); key bar, in-window status line and custom/cassette tooltip now say `q` quits; listeners off with no account |
| D-003 | fixed | e4b1d9d | hayato_ui::reap::spawn_reaped (+ copies in music-core, filer) for every dropped Child in Cassette, notify, Filer, spawn_detached_argv; unit test proves the child leaves /proc |
| D-005 | fixed | c9c9dc2 | Ours: hayato-notify never destroyed its per-frame wl_shm_pool and wl_region; sway held 355 (audit) / 570 (now) `/tmp/#N (deleted)` fds. pool.destroy() + region.destroy(); check-desktop warns at >=200 |
| D-007 | fixed | 6a72558 | rec 1->5 s, cassette 2->5 s (see HI-002) |
| HI-002 | partial | 6a72558 | vnc/vpn/connect/drives -> 30 s (producers already signal RTMIN+8), rec/cassette -> 5 s. custom/busy stays 1 s: its braille spinner frame is the animation |
| HI-002 (busy) | needs-decision | - | Replace busy's clock-driven braille frame with a CSS animation so the module can be signal-only? (visual change, Design Gate) |
| HI-003 | fixed | 6a72558 | bar-updates caches the count, recounts only when apt lists/dpkg status are newer, defers the first count 30 s off login; also fixed a pre-existing bug: bare `%` in printf format truncated the JSON tooltip. Probe: cached run spawns no apt |
| HI-006 | fixed | 46ceff7 | /usr/local/share/dbus-1/services/org.freedesktop.secrets.service with SystemdService=gnome-keyring-daemon.service; unit allowlisted; check fails on 2+ daemons |
| HI-008 | fixed | fea27d1 | NO_AT_BRIDGE=1/GTK_A11Y=none only while at-spi-bus-launcher is absent; config.d/49-no-a11y-bus.conf imports them into the user manager; probe asserts both sides; troubleshooting entry for screen readers |
| HI-009 | skipped | - | The journal error count lives in core/scripts/check-system.sh (not this repo); hand to desk-core/core package: whitelist WirePlumber "Failed to get percentage from UPower" |
| HI-020 | fixed | 46ceff7 | Invariant 4 rewritten as a table (process, measured RSS, budget, reason) + on-demand units; lxpolkit documented, not made lazy |
| C-014 | fixed | 7187915 | bus fallback computed by a pure tested fn and exported at the top of main, before any thread |

## Commands run
- `python3 -m unittest discover -s scripts/tests -p 'test_*.py'` -> 21 tests OK
- `bash -n scripts/*.sh`, `sh -n bar-updates 90-cli-tools.sh` -> OK
- bar-updates with fake apt (scratchpad): first run empty JSON + deferred count (1 apt call), cached run 0 calls, newer list file recounts; output parses as JSON. The check-desktop probe block run standalone -> OK
- Profile a11y logic sourced in a clean env -> NO_AT_BRIDGE=1 on this host (no launcher)
- waybar config.jsonc parses after comment strip
- Live baseline: installed (old) `hayato gamepad` = 635 voluntary context switches in 5 s (127/s) -> new probe fails it; sway holds 570 anonymous shm fds -> new probe warns
- No cargo/rustc on host: no Rust compiled, no rustfmt/clippy run.

## CI must verify (uncompiled Rust)
- gamepad.rs: `evdev::Device` must implement `AsRawFd` (used for poll); libc inotify/poll constants; `poll_timeout` const-generic; tests.
- connect.rs: the `Wake` select restructure inside `tokio::select!` (librespot Discovery stream Item = Credentials); new tests.
- notify wayland.rs `pool.destroy()` / `region.destroy()`; main.rs `fallback_bus_address` + test.
- hayato_ui::reap (new module, test spawns `true`), music-core `spawn_reaped`, filer `tools::{reap, spawn_reaped}` incl. moving `child` inside the let-chain block.
- cassette snapshot test now asserts "q quit" is visible at 120x36; main.rs tooltip test asserts "q inside it quits".
- rustfmt: code written by hand to rustfmt style; `cargo fmt --check` may still flag line breaks.

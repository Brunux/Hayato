# Lane HI - Session/performance/integration + DX/docs/release hygiene

Audited 2026-11-28 on the live host (kernel 7.2.7-mt81, hayato 0.7.0). Read-only. Evidence in
`reports/audit-2026-11-28/evidence/`. No Rust toolchain and no shellcheck on this host (see HI-023).

## check-system.txt FAIL/WARN triage (11 lines, session user)

| Line | Verdict | Cause |
|---|---|---|
| FAIL no Install Hayato row (231) | stale check | `check-desktop.sh:1633` reads root-only `hayato menu --rows`; `install` lives in `PALETTE_EXTRA` (verified: `hayato menu palette --rows` has it). HI-010 |
| FAIL no Share this screen row (277) | stale check | `check-desktop.sh:2173`; root menu now has `share`/`connect`, `vnc` is palette-only. HI-010 |
| FAIL root menu lost Camera row (323) | stale check | `check-desktop.sh:2815`; camera is palette/Studio. HI-010 |
| FAIL root menu lost rows bar-menu had (449) | stale check | `check-desktop.sh:3677` loop vs root surface; `menu/table.rs` `BAR_MENU_KEYS` is satisfied by ROOT or PALETTE_EXTRA. HI-010 |
| FAIL welcome text lacks Alt+/ (299) | REAL product bug | welcome card prints `Alt+Ctrl+K`, binding is `Alt+/`. HI-011 |
| FAIL scratchpad lost its key (377) | stale check AND stale manual | real keys are `Alt+minus`. HI-012 |
| FAIL monitor hotplug hook (342) | stale check | needs `$DESKTOP_REPO`, host has none; installed files exist and `--hotplug-check` exits 0. HI-013 |
| FAIL no active theme (558) | local state + stale rule | `~/.local/state/hayato/theme` absent; `theme next` falls back to tokyo-night. HI-014 |
| FAIL ~/Games missing (533) | local state (likely) | HI-015 |
| WARN gnome-keyring-daemon.service (384) | real, allowlist gap | HI-006 |
| WARN 9 journal error lines (625) | kernel/PAM noise | HI-007, HI-008, handoff B |

## Part H - session and performance

### HI-001 hayato gamepad spawns swaymsg every second with no pad attached
- Severity: P1
- Confidence: confirmed
- Where: desktop/rust/crates/hayato-cli/src/gamepad.rs:72-76 (focus poll), :80-84 (enumerate every 2 s), :199 (8 ms sleep), :250-260 (`focused_app`)
- Evidence: the loop refreshes `focused_app()` every 1 s unconditionally; that runs `swaymsg -t get_tree -r` and parses the whole JSON tree. `evdev::enumerate()` opens every `/dev/input/event*` every 2 s. `sleep(8ms)` is 125 wakeups/s forever. `ps`: pid 2338 has 12 s CPU in 3766 s uptime (0.3%) while no pad is ever found (rss-t0.txt: pid 2338 `hayato gamepad`).
- Failure scenario: laptop idle on battery, no controller ever plugged in: 1 process spawn plus a sway tree serialisation per second plus 125 timer wakeups/s, preventing deep idle on a 4 GB ARM machine. This is the "polling daemon" invariant 4 forbids, inside the one allowed daemon.
- Fix direction: skip `focused_app()` while `pads.is_empty()`, block on `poll`/inotify on `/dev/input` (or sleep 250 ms when idle), and use sway IPC `window` events instead of get_tree. Add "idle with no pad = zero spawns" to invariant 15.

### HI-002 Eight Waybar pollers run at 1-10 s although they are signal-driven
- Severity: P2
- Confidence: confirmed
- Where: ~/.config/waybar/config.jsonc (source desktop/uis/sway/files/home/.config/waybar/config.jsonc): `custom/rec` interval 1 (:178), `custom/busy` 1 (:198), `custom/cassette` 2 (:187), `custom/sysmon` 5 (:135), `custom/drives` 5 (:237), `custom/connect` 5 (:273), `custom/vpn` 10 (:264), `custom/vnc` 10 (:228), `custom/keyboard-layout` 10 (:246, runs `swaymsg get_inputs | jq`), builtin `network` 3 (:287)
- Evidence: all of them also carry `"signal": 8`. Idle bar = about 200 process spawns/min. Each `--bar` call measures 4-13 ms, so waybar plus sway burn roughly 3% of a core (waybar 110 s, sway 134 s CPU in 61 min).
- Failure scenario: the bar never lets the SoC idle; most of these modules are empty 99% of the time (rec, busy, vpn, connect, vnc).
- Fix direction: `interval` large or 0 plus the signal for state-file modules (rec, busy, vnc, connect, vpn). Invariant 21 says only bluetooth/vnc/network poll; update it with the real list and a "no module under 5 s unless it animates" rule.

### HI-003 `apt list --upgradable` runs at every Waybar start
- Severity: P2
- Confidence: confirmed
- Where: desktop/uis/sway/files/home/.config/bin/bar-updates:4; config.jsonc:203-207 (waybar executes once at launch, then every 21600 s)
- Evidence: `time apt list --upgradable` = 0.43 s CPU on this host.
- Failure scenario: the login burst (sway, waybar, notify, workstyle, swayidle, polkit, wlsunset) gets 0.4 s more CPU on the cores at the moment the desktop should appear.
- Fix direction: delay the first run or read the apt-daily result file instead of invoking apt. Other lazy candidates: `night-light login`, `lxpolkit` (HI-020).

### HI-004 Documented "greetd does not wait for NetworkManager" is not in effect
- Severity: P2
- Confidence: confirmed (effect), cause not isolated
- Where: core/AGENTS.md "Boot-speed defaults"; core/scripts/rootfs-setup.sh:358-365 and core/scripts/build-core-deb.sh:102 (`90-no-network-wait.conf`); /etc/systemd/system/systemd-user-sessions.service.d/90-no-network-wait.conf
- Evidence: the drop-in is loaded (`DropInPaths=` set) but `systemctl show systemd-user-sessions -p After` still lists `network.target`. `systemd-analyze critical-chain greetd.service`: greetd @3.746s <- plymouth-quit-wait <- systemd-user-sessions @3.648s <- network.target @3.645s <- NetworkManager.service @3.338s +306ms <- dbus.service.
- Failure scenario: the greeter appears 0.3-0.4 s later than the documented design, and no check asserts the chain so it stays hidden.
- Fix direction: find why the reset `After=` leaves network.target and add a `check-core.sh` probe on `systemctl show systemd-user-sessions -p After`.

### HI-005 Boot critical chain: items that could be lazy or parallel
- Severity: P2
- Confidence: likely
- Where: boot.txt (`dev-mmcblk0p3.device` 1.286 s, `systemd-udev-trigger` 1.254 s, `depthcharge-tools.service` 617 ms, `upower` 610 ms, `udisks2` 362 ms); enabled: openvpn, ufw, sshd-keygen, e2scrub_reap, apt-daily*, serial-getty@ttyS0 (enabled-runtime)
- Evidence: userspace 4.2 s; graphical.target (3.88 s) is gated by `serial-getty@ttyS0` and `power-profiles-daemon` (107 ms) but greetd (3.75 s) is not; `depthcharge-tools.service` is `After=local-fs.target boot-complete.target` so it can slide later; upower is `disabled`, bus-activated and idles out, yet it ran at boot.
- Failure scenario: no hard failure; roughly 0.6-1 s of udev/NM/depthcharge work competes with the greeter on the big cores.
- Fix direction: do not enable `serial-getty@ttyS0` unless `console=` names it; disable `openvpn.service` (no configs, `/etc/openvpn/{client,server}` empty); keep udisks2/upower bus-activated. No new AGENTS rule needed.

### HI-006 gnome-keyring runs twice and is outside the resident allowlist
- Severity: P2
- Confidence: confirmed
- Where: /usr/share/dbus-1/services/org.freedesktop.secrets.service (`gnome-keyring-daemon --start --foreground --components=secrets`) vs /usr/lib/systemd/user/gnome-keyring-daemon.service (`--components=pkcs11,secrets`); desktop/scripts/check-desktop.sh:3573-3586 (allowlist)
- Evidence: pids 7433 and 7436, both children of `systemd --user` (2254), at 21:09:08; journal "The Secret Service was already initialized" x2 and "discover_other_daemon: 1". Started on demand by the first client (Chromium/gcr-prompter), not at login.
- Failure scenario: two keyring daemons race for the Secret Service name; one logs the error and lingers, and every check run shows a WARN.
- Fix direction: mask `gnome-keyring-daemon.socket/.service` (user) and keep the D-Bus-activated one, or override the D-Bus service with `SystemdService=gnome-keyring-daemon.service`; then add the unit to the allowlist and to invariant 4.

### HI-007 PAM "/usr/lib/pam.d is not supported" - user manager runs without its PAM stack
- Severity: P2
- Confidence: suspect
- Where: journal-warn.txt (`(systemd)[2082]`, `[2254]`); /usr/lib/pam.d/systemd-user (pam_limits, pam_keyinit, pam_systemd, common-session-noninteractive) while /etc/pam.d has no `systemd-user`
- Evidence: libpam0g 1.7.0-8 on this image does not read the vendor dir; the user manager falls back to `/etc/pam.d/other`.
- Failure scenario: `user@1000` loses pam_limits (rtprio/memlock for PipeWire) and pam_keyinit; latent today, visible as an error line on each boot.
- Fix direction: ship `/etc/pam.d/systemd-user` (copy of the vendor file) in hayato-core and add a `10-core.sh` probe.

### HI-008 AT-SPI bus warning on every GTK/portal start
- Severity: P2
- Confidence: confirmed
- Where: journal-warn.txt (xdg-desktop-portal-gtk 21:02:25, gcr-prompter 21:09:09); `/usr/libexec/at-spi-bus-launcher` and `org.a11y.Bus.service` absent
- Evidence: at-spi2-core is not installed (zero-bloat choice).
- Failure scenario: each GTK4 app or portal start writes an error line, hiding real errors; `check-system` counts error-priority lines.
- Fix direction: export `NO_AT_BRIDGE=1` (and `GTK_A11Y=none`) from `etc/profile.d/90-cli-tools.sh` or the sway session env; note it beside invariant 23.

### HI-009 WirePlumber "Failed to get percentage from UPower" at session start
- Severity: P2
- Confidence: likely
- Where: journal-warn.txt (wireplumber[2281] 21:02:25); `systemctl is-enabled upower` = disabled (bus-activated, exits when idle, restarted 21:09:09 by another client)
- Evidence: `NameHasNoOwner` means WirePlumber's Bluetooth battery query does not request activation.
- Failure scenario: a BT headset battery percentage is missing from the audio UI until something else starts UPower; the log line is cosmetic.
- Fix direction: accept (lazy by design) and whitelist the line in the journal check.

### HI-010 Menu reorganisation left four check-desktop.sh probes testing the old root menu
- Severity: P2
- Confidence: confirmed
- Where: desktop/scripts/check-desktop.sh:73 (`MENU_ROWS` = root surface only), :1633, :2173, :2815, :3677; desktop/uis/sway/files/usr/share/doc/hayato/05-system.md:445 ("the root menu (*Install Hayato*)")
- Evidence: `hayato menu --rows` (40 rows) has `share`, `connect`, `studio`, `lens` but not `install`, `vnc`, `camera`, `ssh`, `qr`, `dns`, `media`, `tz`, `clean`, `swap`, `kill`, `suspend`, `hibernate`; all are in `hayato menu palette --rows`. Commits 2d5f685 and 9a5296a moved them; the check was not updated and CI cannot run it.
- Failure scenario: `check-system.sh` reports 4 FAIL on a healthy image, so the real FAIL (HI-011) is easy to dismiss; the manual sends users to a root-menu row that is not there.
- Fix direction: probes use root OR `hayato menu palette --rows`; add a Rust test pinning the row keys `check-desktop.sh` greps. Fix 05-system.md:445.

### HI-011 First-run welcome card and sway README advertise the wrong keybindings key
- Severity: P1
- Confidence: confirmed
- Where: desktop/uis/sway/files/home/.config/bin/hayato-welcome:38 (`Alt+Ctrl+K every key binding`); desktop/uis/sway/README.md:547,552,591; real binding etc/sway/config.d/24-keys.conf:12 (`$mod+slash`); manual 01-welcome.md:45, 02-menus.md:17, 03-shortcuts.md:62 say `Alt+/`
- Evidence: `hayato-welcome --print` lists `Alt+Ctrl+K`; 24-keys.conf has no such binding; check-desktop.sh:2559-2568 caught it.
- Failure scenario: a new user presses the key the one-time welcome card names and nothing happens; the card is shown once per install, so they never see the right key.
- Fix direction: change the card and sway README to `Alt+/`; keep the check (it already expects the nine keys).

### HI-012 Scratchpad keys documented in the manual do not exist
- Severity: P2
- Confidence: confirmed
- Where: desktop/uis/sway/files/usr/share/doc/hayato/07-agents.md:37-39 (`Alt+Ctrl+grave` show, `Alt+Shift+grave` send); check-desktop.sh:3437 greps `mod+Ctrl+grave scratchpad show`; real bindings etc/sway/config:212,215 (`$mod+Shift+minus move scratchpad`, `$mod+minus scratchpad show`)
- Evidence: `grep -rn "Ctrl+grave\|Shift+grave" uis/sway/files/etc` is empty.
- Failure scenario: after Alt+grave became the agent console the manual promises two keys that were never added; the scratchpad bag is reachable only by Alt+minus, which that page never names.
- Fix direction: add the two bindings to 24-keys.conf, or correct 07-agents.md and the check to `Alt+minus`/`Alt+Shift+minus`.

### HI-013 Hotplug probe depends on the repo checkout, not the installed files
- Severity: P2
- Confidence: confirmed
- Where: desktop/scripts/check-desktop.sh:3014-3017 (`[ -f "$DESKTOP_REPO/uis/sway/files/etc/udev/rules.d/91-...rules" ]`)
- Evidence: `DESKTOP_REPO` is empty without a checkout ("Declared packages: SKIP no repository checkout"); `/etc/udev/rules.d/91-hayato-display-hotplug.rules` and `/usr/local/sbin/hayato-display-hotplug` exist and `hayato menu display --hotplug-check` prints `skip`, rc 0.
- Failure scenario: every installed system without the repo reports FAIL for a working hook.
- Fix direction: test `/etc/udev/rules.d` and `/usr/local/sbin` (the automount probe at :3009 already ORs both).

### HI-014 Fresh image has no active theme; the rule behind the FAIL is stale
- Severity: P2
- Confidence: likely
- Where: desktop/scripts/check-desktop.sh:4351-4359; desktop/scripts/build-hayato.sh:281-289 (re-render only if `~/.local/state/hayato/theme` exists); hayato-cli/src/theme.rs:239 (`unwrap_or_else(|| "tokyo-night")`), :481 (`theme diff` returns EXIT_NOTHING)
- Evidence: `hayato theme current` exits 1 "no theme is active"; `~/.local/state/hayato` has clipboard.log, frecency.json, notify, setup.json, welcome but no `theme`. The generated waybar/style.css exists (20:17), so surfaces are Tokyo Night.
- Failure scenario: `theme next` works (falls back), so the check's "no place to start" is false; but `hayato theme diff` (the regeneration/hand-edit witness) is skipped on every fresh image.
- Fix direction: have the image build or first login run `hayato theme set tokyo-night --headless` so state exists; reword the check to say the true consequence.

### HI-015 ~/Games not created on this host
- Severity: P2
- Confidence: suspect (local state)
- Where: desktop/scripts/build-hayato.sh:277-279 (postinst `hayato-games --ensure-layout`, errors discarded with `|| true`); hayato-games/src/main.rs:92-104
- Evidence: `ls ~/Games` is absent although hayato 0.7.0 is installed and the skel synced at 20:17.
- Failure scenario: a postinst that fails silently leaves the library with nowhere to put a ROM until Games is opened once; nothing records why.
- Fix direction: log the postinst failure to a file; the check already names the one-command remedy.

### HI-016 Two long-lived `hayato mcp` processes belong to opencode, not to the session
- Severity: P2
- Confidence: suspect
- Where: rss-t0.txt pids 17124, 25983; parent pid 17048 `~/.opencode/bin/opencode serve --service` (not started by the sway config); registration ~/.config/opencode/opencode.json (`mcp.servers.hayato`, `hayato mcp`)
- Evidence: one `hayato mcp` per opencode session (41 and 28 min old, 6.6 MB RSS each, 0 CPU); fds 0/1/2 are sockets. The server exits on stdin EOF (hayato-mcp/src/server.rs:1-8), so cleanup depends on opencode closing the session.
- Failure scenario: a long-running `opencode serve` keeps one MCP child per session and never reaps idle ones; small today (13 MB) but unbounded over days on 4 GB.
- Fix direction: add an idle-exit to `hayato mcp` (exit after N minutes with no request). Nothing else in Hayato owns this.

### HI-017 Display-hotplug oneshot drops a second plug while the card waits
- Severity: P2
- Confidence: suspect
- Where: desktop/uis/sway/files/etc/udev/rules.d/91-hayato-display-hotplug.rules; usr/local/sbin/hayato-display-hotplug (`sleep 0.7`, `notify-send --wait -t 10000`); hayato-display-hotplug.service `TimeoutStartSec=25`
- Evidence: a udev `SYSTEMD_WANTS` start of an already-activating oneshot is a no-op, and the script blocks up to 10 s on the first-time-monitor card.
- Failure scenario: plug monitor A (card waits), unplug and plug monitor B within 10 s: B gets no toast or Arrange card.
- Fix direction: return immediately and run the card in a `setsid` child, or use a templated unit per event.

### HI-018 Sunset night light uses hard-coded Guadalajara coordinates
- Severity: P1
- Confidence: confirmed
- Where: desktop/uis/sway/files/home/.config/bin/night-light:82 (`wlsunset -l 20.67 -L -103.35`); doc 04-software.md:713-715 ("warms the screen after dark")
- Evidence: process list `wlsunset -l 20.67 -L -103.35 -t 4000`; no setting or timezone-derived latitude in the script.
- Failure scenario: a user in Madrid or Tokyo selects Sunset and gets warm light at the wrong hours (wlsunset computes sunrise/sunset from the fixed point).
- Fix direction: derive lat/lon from the selected timezone or use wlsunset `-S/-s` times; document the limit until then.

### HI-019 Theme-switch / resume / USB pad paths: no defect found
- Severity: P2
- Confidence: confirmed
- Where: hayato-cli/src/theme.rs:355-370 (SIGUSR2 waybar, SIGUSR1 notify/cassette/filer); 23-hayato-screensaver.conf:67-76 (swayidle after-resume: output on, night-light resume, dp-resume stamp)
- Evidence: reload is signal-based with no restarts; resume handles gamma and DP mux; a USB pad plug is seen within 2 s by the gamepad rescan (cost in HI-001).
- Failure scenario: none.
- Fix direction: none; recorded so other lanes do not re-audit.

### HI-020 Resident set is larger than invariant 4 states
- Severity: P2
- Confidence: confirmed
- Where: desktop/AGENTS.md:55 ("No resident daemons except cliphist, workstyle and hayato gamepad"); etc/sway/config:253 (lxpolkit), config.d/20-notifications.conf:5 (hayato-notify), 23-hayato-screensaver.conf:67 (swayidle), 20-waybar.conf:3, night-light (wlsunset)
- Evidence: rss-t0.txt and `ps`: lxpolkit 34 MB, hayato-notify 43 MB, waybar 105 MB, swaybg 17 MB (588 MB virt), workstyle 4.7 MB, wlsunset 1.9 MB, swayidle 2.6 MB, gnome-keyring x2, gvfs x2, five xdg-portal user units.
- Failure scenario: contributors treat invariant 4 as the budget and add residents; reviewers cannot tell what is agreed. sway+waybar+notify+polkit are about 400 MB before any app opens on a 4 GB machine.
- Fix direction: rewrite invariant 4 as a table (process, RSS budget, reason) and make `check-desktop.sh` fail on anything outside it; start `lxpolkit` lazily or document it.

## Part I - DX, docs, release hygiene

### HI-021 VERSION drift: README 0.6.0, devices hard-codes 0.6.0, no devices/VERSION
- Severity: P2
- Confidence: confirmed
- Where: README.md:3 (`# Hayato (\`0.6.0\`)`); devices/scripts/lib-devices.sh:131 (fallback `printf '0.6.0\n'`); devices/tests/test-lib-devices.sh:164,178-179; .github/workflows/umbrella.yml and release.yml verify (compare VERSION, core, desktop only)
- Evidence: `VERSION`, `core/VERSION`, `desktop/VERSION` = 0.7.0; `devices/VERSION` does not exist; the README title is the first version string a user reads.
- Failure scenario: a release whose README says 0.6.0 ships; device packages built outside the umbrella (no `../VERSION`) are stamped 0.6.0 and no gate notices.
- Fix direction: add a README title check to umbrella.yml and release verify; make lib-devices.sh fail instead of falling back; add `devices/VERSION` or state in devices/AGENTS.md that it follows the umbrella.

### HI-022 Submodules appear uninitialised and the umbrella is dirty
- Severity: P2
- Confidence: confirmed
- Where: `.git/config` (no `submodule.*` keys), `.git/modules` absent, core/.git desktop/.git devices/.git are standalone clones; `git submodule status` prints `-<sha>` for all three; `git status` shows ` M core` (core HEAD 2f8c896 vs pin 75a2ed7)
- Evidence: `.gitmodules` uses HTTPS (good); the checkouts were made with plain `git clone` into the paths, so `git submodule init` never ran.
- Failure scenario: `git submodule foreach/update/summary` behave as if the repos were missing; a core commit not in the pin goes unnoticed; the "bump pins" workflow is error-prone.
- Fix direction: run `git submodule init` once; add `./build.sh doctor` printing pin-vs-HEAD per submodule and mention the workflow in README.

### HI-023 No shellcheck anywhere (host, deps script, CI)
- Severity: P2
- Confidence: confirmed
- Where: core/scripts/00-deps.sh (installs rustc, cargo, rust-clippy, rustfmt at :78 but not shellcheck); .github/workflows/*.yml and the three submodule workflows (only `bash -n`); scripts already carry `# shellcheck disable=SC2086` (night-light:88)
- Evidence: `shellcheck` and `cargo` are absent on this host; no workflow mentions shellcheck.
- Failure scenario: check-*.sh (4000+ lines) and the install scripts evolve with only syntax checks; quoting and logic bugs reach hardware, as HI-010 and HI-013 show for the probes.
- Fix direction: add shellcheck to 00-deps.sh and a CI step (`shellcheck -S warning` on scripts/, boot/, check-*.sh); add a "dev host setup" paragraph to README.

### HI-024 Rust CI is not reproducible and not cached
- Severity: P2
- Confidence: confirmed
- Where: desktop/.github/workflows/rust.yml (fmt/clippy/test without `--locked`, only the release build has it; no `rust-toolchain.toml`; no cache action; `apt-get update && install` of GTK4/WebKit dev packages every run); release.yml build jobs use the Debian forky distro rustc
- Evidence: no `desktop/rust/rust-toolchain*`; Cargo.lock is committed (good); `Cargo.toml` has no `rust-version`.
- Failure scenario: a runner image bump adds a clippy lint and `-D warnings` fails main with no code change; CI compiles with ubuntu-latest's rustc and releases with forky's, so code that passes CI can fail the tag build.
- Fix direction: set `rust-version` to forky's rustc, use `--locked` on clippy/test, add `Swatinem/rust-cache`, and test in the same debian:forky container used for releases.

### HI-025 Release/tag has no Rust test gate; the cee34ca failure class can recur
- Severity: P2
- Confidence: confirmed
- Where: .github/workflows/release.yml (`verify` runs `./build.sh validate`, shell only); evidence/ci-runs.txt (desktop `cee34ca release: v0.7.0` failure at 00:59, fixed by e0a05ae at 01:40)
- Evidence: `cee34ca` changed only `VERSION`; `hayato-cli/tests/snapshots/setup-*.txt` embedded the version string; a `v*` tag push builds four images and a GitHub Release without running `cargo test`.
- Failure scenario: a tag is pushed on a red desktop main and the release workflow publishes images from code whose tests it never ran.
- Fix direction: `verify` should require the desktop pin's check-runs to be green (or call rust.yml via `workflow_call`); add a test that renders snapshots with a different VERSION. Extend invariant 8: no test may embed the version.

### HI-026 Doc drift sample: 16 AGENTS.md claims checked, 7 drifted
- Severity: P2
- Confidence: confirmed
- Where: see list
- Evidence:
  1. core: greetd parallel with NM via user-sessions drop-in - DRIFT (HI-004)
  2. desktop inv. 4 residents are cliphist/workstyle/gamepad - DRIFT (HI-020)
  3. desktop crate list (AGENTS.md:15-33) omits `hayato-filer` (11 crates exist); desktop/rust/README.md:3-9 lists only cli/ui/theme - DRIFT
  4. "hayato-theme generating 14 surface configs" - DRIFT, `SURFACES: [Surface; 15]` (hayato-theme/src/store.rs:33)
  5. "16-theme" - OK (`hayato theme list` = 16); specs/013 still says "seven themes"
  6. inv. 21 "custom/bluetooth 30 s, custom/vnc 10 s, network 10 s" - DRIFT (network 3 s, eight more pollers, HI-002)
  7. inv. 8 VERSION via `include_str!` - OK (version.rs:10)
  8. inv. 15 gamepad pid lock - OK (gamepad.rs:55); the no-polling spirit - DRIFT (HI-001)
  9. `hayato-mcp` never ships apply tools - OK (REFUSED list manifest.rs:337-360)
  10. inv. 23 sbin PATH via `90-cli-tools.sh` - OK
  11. Cloudsmith push only with CLOUDSMITH_API_KEY - OK (release.yml:359-363)
  12. `systemd-binfmt` masked - OK
  13. devices: no hardcoded home paths in board files - OK (grep empty)
  14. devices: SBS EIO patches exist - OK
  15. desktop heading "(No Hardcoded Paths!)" vs 49 tracked files with `/home/brunux` - DRIFT (HI-029)
  16. Feature Witnesses "docs `01`-`07`" - DRIFT, the manual is 01-10
- Failure scenario: LLM contributors (the stated audience) trust invariants that no longer hold and re-introduce what AGENTS forbids.
- Fix direction: correct the items above; add a small `check-agents` script that greps numeric claims (crate count, SURFACES, theme count, manual page range).

### HI-027 Hayato Connect ships with a "Draft (pre-implementation)" spec outside the spec CI
- Severity: P2
- Confidence: confirmed
- Where: specs/hayato-connect.md:3; specs/README.md index (no row); .github/workflows/specs.yml globs `specs/[0-9][0-9][0-9]-*.md`; code `hayato connect`, Waybar `custom/connect`, root-menu `connect` row (commits 5481339, 8d3239f)
- Evidence: the file has no number, so none of the Status/Phase/Model/Branch/witness gates apply; seven check-desktop.sh probes and docs 01/02 already mention Connect, so it is shipped.
- Failure scenario: the 0.7 feature added through a new flow has no hardware report, no acceptance ticks and a status that says it is not built.
- Fix direction: number it (027), set Status honestly (in progress plus the gap), link it in the index.

### HI-028 Spec index: most specs read "in progress" for shipped work
- Severity: P2
- Confidence: likely
- Where: specs/README.md section 9 (007-015 and 021-026 `in progress`, 020 `draft`); specs/026-hayato-rebrand.md (the rebrand shipped in 0.6.0 per README); 024 is the running CI
- Evidence: specs.yml prints a note only for merged specs lacking evidence; nothing flags an `in progress` spec whose code merged long ago. `reports/` holds hardware cards for only 001-004 and 016.
- Failure scenario: status cannot tell a contributor what is done; "merged requires a hardware report" keeps 20 specs permanently in progress.
- Fix direction: add a `shipped` state (code merged, report pending) or enforce the gap in the parenthetical.

### HI-029 49 tracked files hard-code `/home/brunux` while AGENTS says "No Hardcoded Paths"
- Severity: P2
- Confidence: confirmed
- Where: `git grep -l /home/brunux -- uis` (49 files: etc/sway/config, config.d/*.conf, desktop entries); substitution in desktop/scripts/build-hayato.sh:180-192 and core/scripts/rootfs-setup.sh:424-426; desktop/scripts/make-theme.sh:21
- Evidence: e.g. 20-brightness.conf:10 `exec /home/brunux/.config/bin/osd ...`; only a build-time `sed` rewrites it, and only when the image user differs.
- Failure scenario: a file added outside the sed roots, or a checkout run as another user, silently points at a non-existent home; the substitution contract is not stated in AGENTS.
- Fix direction: document the literal as a build-time token in desktop/AGENTS.md and add a check that the installed tree has no `/home/brunux` when the user is not brunux.

### HI-030 Onboarding blockers for a new contributor following README
- Severity: P2
- Confidence: likely
- Where: README.md "Clone & Build"; no CONTRIBUTING.md in any repo; the Rust dev loop appears only in desktop/AGENTS.md:11-13
- Evidence: README goes from `git clone --recursive` and `sudo ./core/scripts/00-deps.sh` straight to a full image build (root, debootstrap, 6-8 GiB); it never gives the Rust-only loop (`cargo test --manifest-path desktop/rust/Cargo.toml`), says the `taskset` pinning is MT8192-only, or notes that 00-deps (not the user) installs the toolchain that this host lacks. The default live login `brunux`/`debian` is on README:53.
- Failure scenario: a first-PR contributor on x86 cannot tell which checks to run before pushing, so CI is their first feedback (HI-023, HI-024).
- Fix direction: add a "Develop without building an image" section (cargo fmt/clippy/test, `./build.sh validate`, python unittest) and link the three witnesses; consider a `./build.sh check-dev` that runs the rust.yml commands.

## Hygiene checked, no finding

- `REVISION` at repo root is untracked and ignored (`.gitignore:11`); no `*.img*`/`*.nmconnection` tracked. Largest tracked files are wallpapers (<2 MB) and site GIFs; umbrella `.git` is 42 MB, desktop 48 MB.
- `Cargo.lock` is committed; `.gitmodules` uses HTTPS; `release.yml` verifies tag vs VERSION/core/desktop and the release-notes file.
- Workflow action pins are tags (`checkout@v4`, one `@v5` in specs.yml) not SHAs; minor inconsistency.

## Handoffs

handoff: A core - HI-004 (user-sessions drop-in ineffective), HI-007 (systemd-user PAM stack missing under libpam 1.7), HI-006 (second gnome-keyring via the D-Bus service file), HI-005 (openvpn/serial-getty enablement, depthcharge-tools ordering)
handoff: B devices - journal error lines `coreboot_table ... error -22`, `ASoC Playback_12: no backend DAIs enabled`, `bpf-restrict-fs ... Operation not supported` (check-system.txt:625-632); devices/scripts/lib-devices.sh:131 hard-coded 0.6.0 (HI-021)
handoff: C rust - HI-001 (gamepad.rs polling), HI-014 (theme state seeding), HI-024 (rust-version, --locked, toolchain pin)
handoff: D leaks/runtime - HI-016 (two `hayato mcp` children of `opencode serve --service`, pids 17124 and 25983; idle-exit and EOF handling in hayato-mcp/src/server.rs), HI-017 (oneshot drops events), HI-001 (spawn pattern)
handoff: EF ui-ux+navigation - HI-011 (welcome card key), HI-012 (scratchpad keys), HI-010 (Install/Camera/Share removed from the root menu but the manual still names them)
handoff: G security - README.md:53 default live account `brunux`/`debian`; HI-007 (user manager falls back to `/etc/pam.d/other`)

## Verification (orchestrator, 2026-11-28)
- HI-001 — Verdict: CONFIRMED (P1). Live: pid 2338 had 629 voluntary context switches in 5 s with no pad attached (~125 wakeups/s, `thread::sleep(8ms)` at gamepad.rs:199), and `focused_app()` (gamepad.rs:250) spawns `swaymsg -t get_tree -r` every 1 s (~86k spawns/day).
- HI-011 — Verdict: CONFIRMED (P1). hayato-welcome:38 and uis/sway/README.md:547,552 say `Alt+Ctrl+K`; 24-keys.conf:12 binds `$mod+slash`.
- HI-018 — Verdict: CONFIRMED (P1). night-light:82 `schedule) _args="-l 20.67 -L -103.35 ..."` — Guadalajara coordinates for every user.

# Lane D - Resources, leaks and live runtime (2026-11-28, google-asurada)

Method: t0 snapshot (`evidence/rss-t0.txt`) vs t+5 min and final (`evidence/rss-t30.txt`); 13 surfaces driven live on workspace `audit`
(find, grep, software, qr, lens, notify, games, settings, notes, studio-open, share, connect, menu root, cassette, hayato-filer),
each with before/after process, `ss -tulpn`, `pactl list short modules`, /tmp and $XDG_RUNTIME_DIR diffs; qr and notes opened/closed 10x each.
Not driven: installer, VNC, capture/record, Ask, pairing, lock/power. Screenshots in `evidence/shots/`.

Summary: no orphan processes, null-sinks or stale listeners from any Hayato TUI after close. 10x open/close of qr and notes: hayato-notify
(43844 kB / 12 fd / 6 thr), waybar (98368 kB / 45-47 fd / 30 thr) and sway (217616 kB, fd 480-486) flat, no monotonic growth.
Share and Connect listeners (tcp/udp 0.0.0.0) are gone when the window closes. The findings below are the residue.

### D-001 Cassette starts a LAN Spotify Connect receiver at launch, no login
- Severity: P1
- Confidence: confirmed (reproduced live)
- Where: desktop/rust/crates/hayato-music-core/src/connect.rs:1-12 (librespot-discovery zeroconf); live: `hayato-cassette --toggle`
- Evidence: `udp UNCONN 0.0.0.0:5353 ("hayato-cassette",fd=12)` / `udp *:5353` / `tcp LISTEN *:43171 ("hayato-cassette",fd=11)`; 11 threads, 17 fds, ~5 s after launch, before any login or play
- Failure scenario: user presses Alt+M to look at the library; the process advertises "Hayato Cassette" over mDNS and accepts TCP on all interfaces (public wifi, hotel LAN) for as long as the process lives, which is until `Q` since `Esc` only hides to scratchpad. Contradicts the "Zero-daemon / closing stops all ports" promise Connect makes and AGENTS invariant 4 spirit.
- Fix direction: start zeroconf only when the user enables "Cassette as Spotify device" (or bind loopback until then); add an AGENTS.md rule that no screen may listen on non-loopback unless a visible toggle is on.

### D-002 Cassette stays resident hidden in the scratchpad with listeners
- Severity: P1
- Confidence: confirmed
- Where: desktop/rust/crates/hayato-cassette/src/main.rs:216-220 (`hide_to_scratchpad`), screen.rs:1491 `Esc hide`; live pid 81043
- Evidence: after `Esc` the pair `foot(81042) / hayato-cassette(81043)` and the three sockets of D-001 stayed alive in `__i3_scratch`; only `Q` + Return ended it (then `hayato-cassette.pid` and `mode` were removed, `cassette.log` stays, 0 bytes)
- Failure scenario: every user who opens Cassette once and presses Esc keeps ~1 foot + 11-thread process and the listeners for the whole session (4 GB device, RSS of filer-class GTK apps is 200 MB; cassette adds a resident decoder/provider hub).
- Fix direction: invariant 4 lists only cliphist/workstyle/gamepad as resident; either add Cassette to that list with its listener policy (D-001) or make Esc quit when nothing is playing.

### D-003 Dropped `Child` handles in long-lived processes leave zombies
- Severity: P2
- Confidence: likely (static; no zombie available live)
- Where: hayato-music-core/src/mpris.rs:300 (`let _ = cmd.spawn()` notify-send per track change, in resident cassette); hayato-notify/src/wayland.rs:41-48 (spawns `hayato-files` per "open folder" click, resident notify); hayato-cli/src/system/mod.rs:347 `spawn_detached_argv`; hayato-filer/src/tools.rs:6-24
- Evidence: `let _ = cmd.spawn();` (mpris.rs:300); no `SIGCHLD`/`wait`/`sigaction` anywhere in `crates/` (`grep -rnE 'SIGCHLD|sigaction'` returns nothing)
- Failure scenario: Rust never reaps a dropped Child. Cassette plays a 200-track queue with track cards: ~200 `<defunct>` notify-send entries until the process exits; same for hayato-notify (alive all session) per folder click. PID table growth is slow, but `ps` and any future "orphan" check become noisy.
- Fix direction: a shared `spawn_reaped()` that moves the Child into a one-shot `thread::spawn(move || child.wait())` (or double-fork); add to AGENTS.md "never drop a Child in a resident process".

### D-004 Root-owned `hayato-*.XXXXXX` temp dirs left in /tmp by check-desktop.sh
- Severity: P2
- Confidence: confirmed (leak present now); cause suspect
- Where: desktop/scripts/check-desktop.sh:493,583,719,780,810,2497,2574 (`mktemp -d`, `rm -rf` only on the straight-line path, no `trap`); live /tmp
- Evidence: `drwx------ 2 root root /tmp/hayato-busy-probe.8LYXsf`, `hayato-night-light-conf.*`, `hayato-night-light-probe.*`, `hayato-osd.*`, `hayato-saver.*`, `hayato-tablet-probe.*`, `hayato-welcome.*` (all 21:58-21:59, `Permission denied` for the user)
- Failure scenario: `check-desktop.sh` run as root (see evidence/check-system-as-root.txt) that fails or is interrupted mid-way leaves 0700 root dirs the user cannot remove; harmless in tmpfs but accumulates on a device with long uptime.
- Fix direction: one `trap 'rm -rf "${_tmps[@]}"' EXIT` registry in check-desktop.sh.

### D-005 sway RSS 136 MB -> 217 MB in 5 min, 355 held wl_shm pool fds
- Severity: P2
- Confidence: suspect (growth stopped at 217616 kB; client attribution not proven)
- Where: live pid 2276; evidence/rss-t0.txt vs rss-t30.txt
- Evidence: `sway rss 136836 -> 210764 -> 217616 kB`; `RssShmem 84160 kB`; `/proc/2276/fd`: 378 `(deleted)` of which 355 `/tmp/#N (deleted)` (sizes 110160/369920/218960/195840 B repeated, 153 identical 110160-byte files); no other process holds them. fd count then flat (480-486) through 20 open/close cycles.
- Failure scenario: a client creates many wl_shm pools without destroying them (Chromium pid 10528 is the only non-Hayato GUI; those 110 KB pools look like cursor/icon/tooltip surfaces, possibly the Waybar sysmon tooltip). On a 4 GB machine (MEM 74%, swap 13%) the compositor's footprint is the one that cannot be swapped. Hayato's own windows did not add fds on close.
- Fix direction: HI lane to run `swaymsg -t get_tree` per-pid correlation when Chromium and Waybar are restarted separately; add a "sway fd/RSS ceiling" line to check-desktop live probe.

### D-006 Empty `$XDG_RUNTIME_DIR/hayato-connect` survives Connect exit
- Severity: P2
- Confidence: confirmed
- Where: desktop/rust/crates/hayato-cli/src/system/connect/ (runtime dir creation); live `/run/user/1000/hayato-connect`
- Evidence: `drwxrwxr-x 2 brunux brunux 40 Nov 28 22:08 /run/user/1000/hayato-connect` (empty) after window closed, process tree gone, listeners gone
- Failure scenario: none functional; contradicts the "closing stops all" promise only cosmetically and gives a false positive for a "Connect is running" probe that tests for the directory.
- Fix direction: `remove_dir` in the ShareServer/Connect Drop path; probes should use the pid lock, not the directory.

### D-007 Waybar polls three modules at 1-2 s via fork+exec
- Severity: P2
- Confidence: confirmed (measured), impact low
- Where: desktop/uis/sway/files/home/.config/waybar/config.jsonc:178 (custom/rec, interval 1), :198 (custom/busy, interval 1), :187 (custom/cassette, 2)
- Evidence: 5 ms avg `hayato menu studio --bar`, 4 ms `bar-busy`, 6 ms `hayato-cassette --bar`, 6 ms `hayato sysmon --bar`; slower: `hayato menu vpn --bar` 43 ms/10 s, `bar-bt status` 48 ms/30 s, `bar-key` 26 ms/10 s
- Failure scenario: ~3.5 process spawns per second while idle (rec + busy + cassette + sysmon/connect) = ~1-2% of one core and constant wakeups that defeat deep idle on battery; the common case (no recording, no task) is always the "empty" output.
- Fix direction: custom/rec and custom/busy: `interval: once` + `signal` (producers already write a file under hayato-busy; add `pkill -RTMIN+N waybar` on start/stop), keep a slow safety poll (30 s). Invariant 4 already forbids new polling daemons; add a rule to prefer signals.

### D-008 `hayato menu lens` exits with no window when launched from a terminal
- Severity: P2
- Confidence: likely
- Where: desktop/rust/crates/hayato-cli/src/system/lens.rs:442; live run
- Evidence: `foot pid=` (no `hayato-pick` foot appeared in 4 s, no slurp/grim left over, `ps` clean afterwards)
- Failure scenario: Lens is a region-pick tool (slurp first); invoked via `hayato menu lens` with no region it silently ends. Could not distinguish a deliberate headless path from a failure without capture; no process leaked either way.
- Fix direction: print one line to stderr/notify when it exits without a window so the launcher is not a silent no-op.

### D-009 `hayato mcp` x2 belong to `opencode serve`; EOF path is correct
- Severity: P2 (informational)
- Confidence: confirmed
- Where: pids 17124/25983, ppid 17048 = `/home/brunux/.opencode/bin/opencode serve --service` (ppid 1, 12-21 threads); desktop/rust/crates/hayato-cli/src/mcp.rs:99-106, hayato-mcp/src/server.rs:492-501
- Evidence: each mcp holds fd 0/1/2 as unix sockets to opencode; `~/.config/opencode/opencode.json: "command": ["hayato","mcp"]`; `timeout 5 hayato mcp </dev/null` exits rc=0 immediately; `serve()` breaks at end of input and `server.finish()` runs, BrokenPipe maps to EXIT_OK.
- Failure scenario: the two processes are two opencode sessions (started 21:22 and 21:35) whose client (the long-lived opencode service) never closes the pipe; they are idle (1 thread, 6.6 MB RSS, S state, wchan unix_stream_read). Not a Hayato leak; ~13 MB for two. If opencode is restarted they exit.
- Fix direction: none in Hayato; optionally document in the MCP section that one process per client session is expected.

### D-010 Hard-coded `/home/brunux` in shipped sway config
- Severity: P1
- Confidence: confirmed (static)
- Where: desktop/uis/sway/files/etc/sway/config:250; config.d/22-sleep.conf:10,13; 90-screenshot-shortcuts.conf:11-23; 20-brightness.conf:10,13; 20-waybar.conf:3; usr/share/applications/org.hayato.dictate.desktop:5
- Evidence: `etc/sway/config:250:exec /home/brunux/.config/bin/night-light login`; live waybar cmdline is `-c /home/brunux/.config/waybar/config.jsonc`
- Failure scenario: any user other than `brunux` (installer creates arbitrary users; greeter session) gets dead bindings for suspend, lock, screenshot, brightness OSD and no waybar/night-light at login; images built from this tree would ship the builder's home path.
- Fix direction: use `$HOME` (sway expands it in `exec`) or `~/.config/bin` via `sh -c`; add a check-desktop.sh grep gate for `/home/[a-z]` in `uis/sway/files/etc` and `usr/share/applications`.

## Checked and clean
- Surface open/close (find, grep, software, qr, notify, games, settings, notes, studio-open, share, connect, menu root, filer): no leftover processes, sockets, PipeWire modules (only stock modules; no null-sink), or /tmp and $XDG_RUNTIME_DIR files other than D-006.
- hayato-filer: 13 fds, 9 threads, RSS 205 MB open; closes with Ctrl+W; spawns `gvfs-udisks2-volume-monitor` under systemd --user (stock, stays).
- `exec_always workstyle` on `swaymsg reload`: not run (forbidden); reasoned: `02-workstyle.conf:6-8` relies on `workstyle.lock` (present in $XDG_RUNTIME_DIR) and the patched extra copy exits 0; current ps shows a single `workstyle` (pid 2329, 2 thr). `exec` (not `exec_always`) for waybar, hayato-notify, gamepad, swayidle, cliphist: not duplicated on reload.
- Bounded stores: notify history capped (`history_limit` 20-2000, default 200, rewritten on each notification: O(n) read-rewrite per card, acceptable); cliphist 11 entries, library default cap; filer thumbnail cache is on-disk only (0 files); `hayato gamepad` 1 thread, 5 fds, RSS flat (6072 -> 6096 kB).
- Process-group/setsid children (Studio recorders, Capture, Dictate, games) have documented cleanup paths (hud/stop); not exercised (recording forbidden).

## Screenshots and UX notes
- handoff: EF - the Waybar sysmon tooltip ("SYS // LIVE", CPU/MEM/SWP/DSK) is stuck over the top-centre of every screenshot; it overlaps the title row of Connect ("Pairing QR" heading), Filer's path bar and the first row of other windows. Likely the pointer rests on the bar and the tooltip never dismisses on focus change (shots/connect.png, shots/filer.png).
- handoff: EF - Cassette `q` (lowercase) did nothing, `Esc` hides, the palette advertises `Q` for Quit; invariant "Esc unwinds / q quits" is inconsistent for this app (shots/cassette.png).
- handoff: EF - `hayato menu` spawns its own `foot --app-id=hayato-pick` and the invoking process returns immediately, so `foot -e hayato menu X` closes at once; fine for keybindings but surprising for scripts/tests.
- handoff: G - D-001 (LAN listener at launch), plus Connect shows the full pairing URL with `?pair=` token in clear in the TUI (shots/connect.png), shoulder-surfing/screenshot exposure.
- handoff: HI - D-005 sway RSS/fd ceiling; D-007 move rec/busy to signals; D-010 and D-004 as check gates; two `hayato mcp` per opencode session expected (D-009).
- handoff: C - D-003 shared reaped-spawn helper in hayato-ui or hayato-cli::system; check `hayato-filer` 205 MB RSS for a lean mode on 4 GB.
- handoff: A - none from this lane.
- handoff: B - none from this lane.

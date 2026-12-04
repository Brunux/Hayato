# Lane C - Rust correctness (desktop/rust, static review, HEAD e0a05ae)

Scope: `desktop/rust/crates/*`. No toolchain on host; static read only. Overall the code is defensive
(terminal hooks restore on panic and signals, `Input` is char-boundary safe, MCP line cap, trust-store
and installer-state writes are atomic, most `unwrap()` outside tests are provably safe). Findings below
are the exceptions. All paths are relative to `desktop/rust/crates/`.

Counts: P0 0, P1 1, P2 14 (15 findings). (Verifier: original header said P1 6 but only 5 P1s were listed; C-002, C-004, C-005, C-008 downgraded to P2.)

### C-001 Installer safety check is a string-prefix test that fails open
- Severity: P1 (can be P0 if it bites: wipes the running OS disk)
- Confidence: likely
- Where: hayato-cli/src/installer/preflight.rs:339-360 (`check_safety`), :554-567 (`check_machine_safety`), :440-455 (`detect_root_source`), hayato-cli/src/installer/worker.rs:332-343
- Evidence:
  ```
  if clean_root.is_empty() || clean_target.is_empty() { return Ok(()); }
  if let Some(suffix) = clean_root.strip_prefix(clean_target) { ... same_disk ... }
  Ok(())
  ```
  `detect_root_source` returns the literal `"unknown"` when findmnt and /proc/mounts both fail.
- Failure scenario: running root is `/dev/mapper/x`, `/dev/disk/by-uuid/..`, `/dev/root`, `overlay`, or `unknown`. None starts with the target (`/dev/mmcblk0`), so the guard returns Ok and `release_target` + `parted mktable` run on the booted disk. `release_target` (disk.rs:169) also compares a multi-line findmnt answer to `"/"` exactly, so a bind-mounted `/` is not recognised either.
- Fix direction: resolve both sides to the parent whole-disk kernel name (`lsblk -no PKNAME` / `/sys/class/block/*/..`) and compare names; treat unresolvable root as an error (fail closed). Rule to add: installer safety checks fail closed.
- Verdict: CONFIRMED — UI candidate list excludes the root disk via `parent_disk_name` (lsblk -s), but `--target`, `DEVICE_BLOCK` (preflight.rs:224, mod.rs:99-105), the `/dev/mmcblk0` fallback, and the worker/`--clone` re-checks rely only on the string-prefix `check_safety`, which returns Ok for `unknown`/`/dev/root`/mapper roots.

### C-002 Worker re-validates only username and hostname, not the rest of the config
- Severity: P2 (verifier: downgraded from P1)
- Confidence: likely
- Where: hayato-cli/src/installer/worker.rs:314-318; identity.rs:220-251, 364-377 (consumers); config.rs:100-122 (`validate_user_fields`, UI only)
- Evidence:
  ```
  super::config::validate_username(&config.username).and_then(|()| super::config::validate_hostname(&config.hostname))
  fs::write(mnt.join("etc/default/locale"), format!("LANG={locale}\n"))
  format!("XKBLAYOUT=\"{layout}\"") / input "type:keyboard" xkb_layout "{layout}"
  ```
- Failure scenario: the worker runs as root from a config file. Fullname/timezone checks (`..`, `:`, control chars) exist only in the UI path. A config with a newline or `"` in `locale` or `keymap` injects extra lines into `/etc/default/locale`, `/etc/default/keyboard`, `locale.gen` and the sway drop-in. Timezone `..` is blocked only in the UI. No check that `target_disk` is a whole disk (`/dev/sda1` passes: parted would write a GPT inside a partition).
- Fix direction: run `validate_user_fields` plus charset checks for locale (`[A-Za-z0-9_.@-]`), keymap, and `lsblk TYPE=disk` for target in the worker. Rule: the privileged worker never trusts the UI's validation.
- Verdict: PLAUSIBLE, P1->P2 — gap is real, but the worker is reached only via `sudo` (caller already root) and the UI feeds locale/keymap from static `LOCALES`/`KEYMAPS` lists over stdin (ui.rs:342-364, 633-653), so this is defense-in-depth, not privilege escalation; partition-as-target needs a hand-passed `--target`.

### C-003 Installer: unknown/system usernames fail only after the full rsync
- Severity: P2
- Confidence: likely
- Where: hayato-cli/src/installer/config.rs:134-157; identity.rs:263-330
- Evidence: `validate_username` only checks syntax; `useradd -m ... target_user` is run via `run_cmd` after the 70% rsync phase.
- Failure scenario: username `daemon`, `www-data`, `_apt`, `sudo` (already in the image) passes validation, `useradd` fails at phase 3, the install aborts after minutes of copying and a repartitioned disk (point of no return already passed, `first_write = true`).
- Fix direction: reject names present in the live `/etc/passwd`/`/etc/group` (except the uid-1000 user) in `validate_username` or preflight.

### C-004 Connect sync upload truncates the existing file before the body is received
- Severity: P2 (verifier: downgraded from P1)
- Confidence: confirmed
- Where: hayato-cli/src/system/connect/server.rs:1537 (`handle_sync_upload`), :816 (`content_length = val.parse().unwrap_or(0)`)
- Evidence:
  ```
  let Ok(mut out) = File::create(&target) else {...};   // truncates immediately
  ... Ok(0) | Err(_) => { let _ = fs::remove_file(&target); ...
  ```
- Failure scenario: phone syncs `notes.md` over an existing copy; Wi-Fi drops mid-body (or a request omits/chunks Content-Length, parsed as 0 so zero bytes are read). The old file is already truncated, then deleted on error. The user's previous version is lost.
- Fix direction: write to `target.part` in the same dir, `sync_all`, then `rename`; remove only the temp on failure. Rule: received files are committed by rename.
- Verdict: CONFIRMED mechanism, P1->P2 — `compute_diff_plan` (sync.rs:180-214) only pulls when the phone copy is newer or desktop lacks it, so the lost desktop file is the superseded version and the phone keeps the new one; the page JS sends `body: File` (fetch sets Content-Length). Impact is a missing/empty file until next sync, not loss of the only copy.

### C-005 CassetteConfig has required fields: any old/partial/unknown value resets the whole config
- Severity: P2 (verifier: downgraded from P1)
- Confidence: confirmed
- Where: hayato-music-core/src/lib.rs:157-168 (struct), :240-246 (`load_config`), :249-258 (`save_config`)
- Evidence:
  ```
  pub music_dirs: Vec<PathBuf>, pub visualizer: VisualizerMode, pub volume_pct: u8,
  pub show_lyrics: bool, ... pub spotify_client_id: String,   // no #[serde(default)]
  .and_then(|s| serde_json::from_str(&s).ok()).unwrap_or_default()
  ```
- Failure scenario: a config written by an older release (before a field was added), by a newer one (unknown `visualizer` variant after a downgrade), or hand-edited with a typo fails to deserialize. `load_config` silently returns defaults; the next `save_config` (any volume change) overwrites the file, losing `music_dirs` and the Spotify client id. The two newest fields already needed `#[serde(default)]`, so the pattern was hit once.
- Fix direction: `#[serde(default)]` on the struct (+ `Default` impl), `#[serde(other)]` on `VisualizerMode`, and on parse failure rename the bad file to `config.json.bad` instead of overwriting. Rule: every persisted struct is `#[serde(default)]`; parse failure never leads to overwrite.
- Verdict: CONFIRMED mechanism, P1->P2 — fields added after release already carry `#[serde(default)]`, so the upgrade path is safe; reset only happens on downgrade (new VisualizerMode variant) or hand-edit typo, and it loses player prefs (music_dirs, Spotify client id), which are recoverable.

### C-006 Same "parse error -> defaults -> next save overwrites" pattern in other stores
- Severity: P2
- Confidence: likely
- Where: hayato-cli/src/padmap.rs:392-407 (+ save :413-426), hayato-games-core/src/library.rs:244-249, hayato-filer/src/prefs.rs:90-97, hayato-filer/src/state.rs:700-716 and 727-731 (`unwrap_or_default`)
- Evidence: `let Ok(stored) = serde_json::from_str::<Stored>(&text) else { return Self::default(); }` then `save_to` rewrites the same path.
- Failure scenario: a user's pad bindings with one typo or one removed enum variant are silently replaced on the next rebind. (Games `State` and trust store are fine: all fields `#[serde(default)]`.)
- Fix direction: keep a `.bak` of the unparseable file before the first overwrite; surface a banner.

### C-007 Non-atomic writes of user state and config
- Severity: P2
- Confidence: confirmed
- Where: hayato-filer/src/state.rs:713, 739; hayato-filer/src/prefs.rs:108; hayato-cli/src/padmap.rs:426; hayato-cli/src/system/setup/backup.rs:72, 98, 126; hayato-cli/src/system/calc.rs:110; hayato-cli/src/system/layout.rs:93
- Evidence: `let _ = std::fs::write(path, json);` / `std::fs::write(path, format!("{text}\n"))`
- Failure scenario: crash or power loss (Chromebook battery death) during `write` leaves a zero-length or truncated bookmarks/prefs/bindings/backup-policy file; combined with C-005/C-006 the user state is then reset. `backup.rs` flags decide whether backups/clipboard wipe are on.
- Fix direction: share `hayato_theme::store::write_atomic` (or a tiny helper in hayato-ui) and use it everywhere. The atomic writers elsewhere (greeter/mod.rs:109, music-core, notify history, task.rs) also skip `sync_all` before `rename`; add it for files that matter (greeter state, cassette config). Rule: all state/config writes go through one atomic helper.

### C-008 `set_layout` reports success when persisting failed; wrong dir when XDG_CONFIG_HOME is empty
- Severity: P2 (verifier: downgraded from P1)
- Confidence: confirmed
- Where: hayato-cli/src/system/layout.rs:79-94
- Evidence:
  ```
  let base_config = std::env::var("XDG_CONFIG_HOME").map(PathBuf::from).unwrap_or_else(|_| ...HOME/.config);
  let _ = fs::create_dir_all(&config_dir);
  let _ = fs::write(drop_in, content);
  Ok(())
  ```
- Failure scenario: `swaymsg` changes the layout live, the drop-in write fails (read-only, ENOSPC) or `XDG_CONFIG_HOME=""` (set but empty gives the relative path `sway/config.d` in the cwd), UI says success, layout reverts at next login. `code` is also interpolated unquoted-checked into the sway config (`"` or newline in a layout code would break the config); the same drop-in format is generated in installer/identity.rs:374.
- Fix direction: propagate the write error; filter empty env values (as display.rs:300 does); validate `code` against `[a-z0-9_,()-]`.
- Verdict: CONFIRMED mechanism, P1->P2 — swallowed write error and empty-XDG fallback are real (layout.rs:79-94), but `code` comes from parsed `evdev.lst` entries and must first pass `swaymsg`, so injection is not reachable from user input; consequence is a layout that reverts at next login.

### C-009 Menu `wrap()` loops forever on a wide character at width 1
- Severity: P2
- Confidence: likely
- Where: hayato-cli/src/menu/screen.rs:1116-1160 (call at :1078)
- Evidence:
  ```
  let width = width.max(1);
  while word_width > width { let mut cut = 0; ... if cells + w > width { break; } ... 
      out.push(...); out.push(word[..cut].to_string()); word = word[cut..].to_string();
  ```
- Failure scenario: width 1 (tiny window or narrow card) with a CJK/emoji word (cell width 2): `cut` stays 0, `word` never shrinks, `out` grows without bound: UI hang then OOM kill while the terminal is in raw mode.
- Fix direction: if `cut == 0` force at least one char (`cut = first.len_utf8()`), as `system/manual.rs:182` does with `width.max(8)`.

### C-010 Calculator parser has no recursion limit
- Severity: P2
- Confidence: confirmed
- Where: hayato-cli/src/system/calc.rs:388-430 (`parse_expression` / `parse_prefix`), :532 (`parse_unary_fn`)
- Evidence: `Some('(') => { self.advance(); let value = self.parse_expression(0)?; ...` and `Some('-') => Ok(-self.parse_prefix()?)`; no depth counter anywhere.
- Failure scenario: pasting or typing tens of thousands of `(` or `-` (or `hayato calc "((((..."`) overflows the stack: SIGSEGV abort. The panic hook does not run for stack overflow, so the terminal is left in raw mode / alternate screen.
- Fix direction: depth counter (limit ~200) returning `Err("too deeply nested")`, and cap input length.

### C-011 Filer cross-device move: no fsync, mtimes lost, FIFOs hang the copy
- Severity: P2
- Confidence: likely
- Where: hayato-filer/src/fs/ops.rs:167-173 (`move_item_simple`), :373-380 (batch Move), :427-480 (`copy_recursive_with`)
- Evidence: `copy_recursive_with(&src,&dst,..).and_then(|()| remove_path(&src))`; copy uses `File::open(src)` for any non-dir, non-symlink and only restores permissions.
- Failure scenario: (a) moving to a USB stick: source is deleted right after `write_all` with no `sync_all`; unplug/power loss before writeback loses the only copy. (b) mtime, xattrs and ownership are not preserved on the copy+delete path. (c) a FIFO or socket inside a copied folder blocks `File::open` forever (device node reads can be endless).
- Fix direction: `sync_all` before `remove_path`; copy mtimes (`filetime`/`utimensat`); skip non-regular files with a message.

### C-012 Installer `rewrite_home_prefix` follows symlinks (cycle = stack overflow, escape = edits host files)
- Severity: P2
- Confidence: suspect
- Where: hayato-cli/src/installer/identity.rs:513-531
- Evidence: `if p.is_dir() { rewrite_home_prefix(&p, ..) } else if p.is_file() { ... fs::write(&p, txt.replace(..)) }` (`is_dir/is_file` follow symlinks; no depth limit)
- Failure scenario: running as root on the target mount, a symlink loop under `~/.config` recurses until stack overflow, killing the worker mid-install (the `MountedTarget` Drop never runs, so the mounts stay). An absolute symlink such as `~/.config/x -> /etc/foo` makes it rewrite the host's file, not the target's.
- Fix direction: use `entry.file_type()` (no symlink following), skip symlinks, add a depth limit.

### C-013 ChrootBinds / `umount -lf` and cleanup ignore failures
- Severity: P2
- Confidence: suspect
- Where: hayato-cli/src/installer/identity.rs:59-70 (Drop), disk.rs:116-127 (`MountedTarget::drop`), disk.rs:160 (`swapoff` result ignored)
- Evidence: `let _ = Command::new("umount").arg("-lf").arg(&p).status();`
- Failure scenario: a lazy unmount hides a still-busy mount (the chroot'd `locale-gen` child or `chpasswd` lingering); a later `umount` of the root then reports success while kernel buffers are not yet flushed, or the user is told "installed" while `/mnt/target/dev` remains. Also `swapoff` failure on the target's swap partition is ignored and then `parted` runs on an in-use device.
- Fix direction: log non-zero exits of cleanup commands to the install log and fail the install if the final non-lazy unmount fails. (Leaks of mounts themselves belong to lane D.)

### C-014 `std::env::set_var` called from a spawned thread (notify daemon)
- Severity: P2
- Confidence: suspect
- Where: hayato-notify/src/main.rs:115-124
- Evidence: inside the D-Bus thread closure: `unsafe { std::env::set_var("DBUS_SESSION_BUS_ADDRESS", ...) }` while the main thread reads the environment (`std::env::var` in config/theme paths, Wayland connect).
- Failure scenario: a data race on the process environment block (UB per Rust 2024 `set_var` safety contract); in practice glibc `getenv` racing `setenv` can crash the daemon at login when the bus variable is absent.
- Fix direction: compute the address before spawning the thread (main thread, before any other thread starts) or pass it through `zbus::ConnectionBuilder::address`.

### C-015 Runtime-state fallbacks to shared `/tmp` and pid-lock TOCTOU
- Severity: P2
- Confidence: likely
- Where: hayato-cli/src/system/lens.rs:104-105; system/notify.rs:69; system/dev.rs:2070; hayato-music-core/src/lib.rs:235-240 (`runtime_dir`); installer/worker.rs:134 (`/tmp/hayato-install`); hayato-cli/src/gamepad.rs:55-60, 285-296; hayato-cli/src/system/appearance.rs:189, 215, 225
- Evidence: `std::env::var("XDG_RUNTIME_DIR").unwrap_or_else(|_| "/tmp".to_string())` then `join(format!("hayato-lens-{}.png", pid))`; gamepad: read pid file, `/proc/<pid>/cmdline` contains "gamepad", then `fs::write(lock, pid)` (no `O_EXCL`/flock).
- Failure scenario: without XDG_RUNTIME_DIR (ssh/tty session) predictable names in world-writable /tmp allow symlink pre-creation (`grim` writes the PNG through it); two gamepad helpers started together (login race) both pass `already_running` and both inject input. An empty `XDG_RUNTIME_DIR=""` is not filtered by the `unwrap_or_else` forms (only `display.rs:300` filters it).
- Fix direction: one helper `runtime_dir()` (filter empty, else `$HOME/.cache/hayato/run` 0700), `create_new(true)` + flock for pid locks.

## Checked and found sound (no finding)
- `hayato-cli/src/term.rs`: hooks installed before raw mode, panic hook restores first, async-signal-safe handler; greeter `draw` returns early below 32x12, so the u16 math at greeter/screen.rs:1171 and files/mod.rs:152 is guarded.
- `hayato-ui/src/widgets.rs` `Input`: all edits go through char boundaries; `draw_qr` guards before subtracting.
- `hayato-mcp` server: bounded line read (`MAX_LINE`), rate-limit `expect`s are invariant-guarded.
- Trust store, games state, greeter state, filer prefs: every field `#[serde(default)]`, atomic temp+rename (trust store also fsyncs, mode 0600).
- Theme `deny_unknown_fields` only on bundled/validated theme files; a user theme with a newer key is rejected with an error (acceptable, documented in theme validator).
- No `unsafe` found that can be unsound: libc calls are `statvfs`/`localtime_r`/`getpwuid` (non-reentrant `getpwuid` is only used in the filer UI thread), eventfd/poll, `kill`.

handoff: D - installer worker keeps running after the UI is killed (`term.rs` `on_signal` does `_exit` without touching child processes); `ChrootBinds`/`MountedTarget` Drop never runs on `_exit`, `abort` or stack overflow (C-012), so stale `/run/hayato-install/target` mounts and `/proc/<pid>` state-file pid reuse (`worker.rs:185-190`) need a runtime review.
handoff: D - gamepad pid lock (C-015), `hayato-connect` `session.json` runtime marker (`connect/server.rs:1937`) never removed on crash; connect/share TLS handlers have no visible read timeouts on upload loops (`server.rs:1418`, `1545`).
handoff: G - installer writes `%sudo ALL=(ALL) NOPASSWD:ALL` to `/etc/sudoers.d/99-<user>` on every fresh install (`identity.rs:333`); sync upload accepts up to 512 MiB per request with a disk write and no quota (`server.rs:40`, `1514`); `/tmp` fallbacks in C-015; worker trusts a config file read from `/run/hayato-install` or `/tmp/hayato-install` (0755 dir, `worker.rs:120-136`).
handoff: EF - greeter draws nothing below 32x12 (`greeter/screen.rs:1124`) and no message is shown on a tiny terminal; notes preview `wrap` (`notes.rs:889`) never breaks a word wider than the pane.
handoff: A - core install/release scripts must agree with the installer on the unique-username/hostname rules (C-003) and on `/etc/hayato/installation` schema 1 (`identity.rs:421-440`).
handoff: HI - AGENTS.md rules to add: (1) all state/config writes use one atomic helper with fsync; (2) persisted structs are `#[serde(default)]` and a parse failure never overwrites the file; (3) privileged installer worker revalidates every config field and fails closed on safety checks; (4) recursive text parsers carry a depth limit.

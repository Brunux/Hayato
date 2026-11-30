# Fixlog: desk-state (hayato-desktop, branch fix/audit-desk-state)

Worktree: /home/brunux/Dev/Hayato/.worktrees/desk-state (base e0a05ae)

| ID | Status | Commit | Note |
|---|---|---|---|
| C-005 | fixed | f8c2929 | CassetteConfig `#[serde(default)]` + lenient `visualizer` (an unknown variant reads as the default); an unparseable file goes to `config.json.bad`; save is temp + fsync + rename |
| C-006 | fixed | f8c2929 | pad.json is read entry by entry, and a non-JSON file is kept as `.bad` before a save; filer prefs/bookmarks/place order and games state move a broken file to `.bad`; `Bookmark.icon` defaults. No banner (that would be a UI change) |
| C-007 | fixed | f8c2929 | `hayato_theme::store::write_atomic` now syncs the file and the directory; filer, padmap, backup flags, calc history, layout, appearance/workspaces, greeter state/config and setup.json use it. Cassette/games-core do the same inline (no theme dependency, and adding one would need a Cargo.lock change under `--locked`). notify history and task.rs were not touched |
| C-008 | fixed | f8c2929 | `set_layout` returns the persist error, ignores an empty XDG_CONFIG_HOME/HOME, and validates the code `[a-z0-9_,()-]` |
| C-009 | fixed | 2790f5c | `wrap()` cuts at least one char when a glyph is wider than the line |
| C-010 | fixed | 15399da | Calc parser depth limit (200) on prefix/expression recursion and a 4096-char input cap |
| C-011 | partial | 91757a1 | copy `sync_all`s before a move deletes, keeps mtime/atime, refuses FIFO/socket/device with an error (no skip-and-continue; xattrs and ownership not copied) |
| C-015 | partial | 012b40a | `hayato_ui::runtime::runtime_dir()` (empty = unset, fallback /run/user/<uid> or ~/.cache/hayato/run 0700) used by lens, notify/settings DND, translate, setup mic, profile pass file, capture/studio dirs, cassette, appearance. The gamepad pid lock and installer `/tmp/hayato-install` were left alone (other packages) |
| D-004 | fixed | 182174f | check-desktop.sh puts every probe's mktemp under one `_HC_TMP` parent with a chained EXIT trap (tested in scratch: a caller's trap still runs, the dir is removed on `exit 3`); TMPDIR is restored when sourced |
| D-008 | fixed | 182174f | Lens reports a slurp failure that is not a cancel instead of exiting silently |
| HI-010 | fixed | 182174f | menu probes read root + `hayato menu palette --rows` (`ALL_MENU_ROWS`); new `tests/menu.rs` test pins the script's keys, commands and the Install label; 05-system.md points at the palette row |
| HI-013 | fixed | 182174f | hotplug probe reads /etc/udev and /usr/local/sbin first, the checkout as a fallback |
| HI-014 | fixed | 182174f | postinst runs `hayato theme set tokyo-night --headless` (no --force) for a home with no theme state; the check is now a WARN that states the real consequence |
| HI-015 | fixed | 182174f | postinst per-user steps log failures to /var/log/hayato/postinst.log; the Games probe quotes the last ensure-layout line |
| HI-017 | fixed | 8759f71 | the unit writes the card text to `$XDG_RUNTIME_DIR/hayato/hotplug-card` and `swaymsg exec`s `hayato-display-hotplug --card`, then exits. This also fixes the Arrange window dying with the unit's cgroup. EDID text never goes through `sh -c` |
| HI-018 follow-up | fixed | 2790f5c | night-light.conf writer is read-modify-write (keeps `lat=`/`lon=`, comments, unknown keys) through the atomic helper; unit test + 04-software.md |
| G-014 | fixed | 7f2e4ba | `Reply::untrusted` (an `[untrusted content ...]` first line + `provenance: untrusted`) for clipboard_read, desktop_windows, task_list; tool descriptions and the shipped opencode AGENTS.md updated (manifest version unchanged, since descriptions are not hashed) |
| G-015 | fixed | 7f2e4ba | `is_secret_path` adds the agent's auth, Connect, `.local/share/hayato`, browser profiles, the Spotify token and key names; `desktop_screenshot` is refused while the focused title names a credential file (best effort via swaymsg) |
| G-016 | needs-decision | - | Can't verify that OpenCode V2 (`mcp.servers` shape) has a `permission` key, or what its values and "outside workspace" semantics are. Question: confirm the V2 schema (e.g. `"permission": {"bash": "ask", "edit": "ask", "webfetch": "ask"}`) so it can ship with a check witness? AGENTS.md rule 28 already says that MCP tiers are UX gates, not a sandbox |
| G-020 | fixed | 87ff0d2 | no /tmp-pid fallback; `ensure_private_dir` makes the dir 0700 and refuses a symlink or a dir owned by another uid |
| G-021 | partial | 8759f71 | desktop units hardened (NoNewPrivileges, PrivateNetwork, PrivateTmp, ProtectSystem=full, kernel/cgroup protections; offline exposure 6.1); automount skips on logind LockedHint and sanitizes LABEL; check-desktop probe added. `hayato-irq-balance.service` is in devices (not this repo); ProtectHome is not set (the user half needs the home) |

Docs/rules: b304af9 adds AGENTS.md invariants 26 to 30 and updates 04-software, 07-agents and 10-files. 241a116 is a format touch-up.

## Commands run
- `bash -n` on scripts/*.sh, hayato-automount and hayato-display-hotplug (plus `sh -n` on both helpers and the extracted postinst): pass
- `python3 -m unittest discover -s scripts/tests -p 'test_*.py'`: 21 tests OK
- `systemd-analyze verify` on both units: no errors. `systemd-analyze security --offline=yes` on the hotplug unit: 6.1 MEDIUM
- Scratch test of the check-desktop EXIT-trap block: the caller's trap runs and the dir is removed
- check-desktop.sh was not run live (it touches the session)

## CI must verify (Rust not compiled on this host)
- `cargo fmt --all -- --check`: the code was hand-formatted, so expect small rustfmt diffs (run `cargo fmt`)
- `cargo clippy -D warnings` and `cargo test`, especially:
  - `hayato_theme::store::{write_atomic_bytes, keep_unparseable, may_overwrite}` and their tests
  - padmap lenient parse (`serde_json::from_value::<Button>` on kebab keys)
  - music-core `deserialize_with = "lenient_visualizer"` together with struct-level `#[serde(default)]`
  - filer `save_json_atomic<T: ?Sized>`, `File::set_times`, the libc `mkfifo` test
  - mcp.rs `focused_title`/`is_secret_path`, and tests/mcp.rs (provenance, auth.json refusal)
  - tests/menu.rs `every_row_check_desktop_greps_is_in_the_root_menu_or_the_palette`: it assumes `install`, `vnc`, `camera`, `ssh`, `tz` and the rest exist in root ∪ palette, as HI-010 states
  - `hayato_ui::runtime` (new module)
- G-016 (orchestrator) | fixed | 34a563c | permissions ruleset validated against opencode.ai/config.json; actions external_directory + shell confirmed in the v2.4.2 binary; check-desktop probe

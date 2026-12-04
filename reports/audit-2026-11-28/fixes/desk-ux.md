# desk-ux fixlog (R9 + R10), hayato-desktop `fix/audit-desk-ux`

Worktree: `/home/brunux/Dev/Hayato/.worktrees/desk-ux` (base `e0a05ae`).

| ID | Status | Commit | Note |
|---|---|---|---|
| EF-004 | fixed | e4d7800 | QR key bar `c/^Y copy payload` (was `c/^C`); the strip's `^O Open folder` now works (handler took only bare `o`); unit test that Ctrl+C returns Continue and no hint names `^C` |
| EF-005 | fixed | 76b79e5, dff133d | Games: Ctrl+R refresh (rescan), Ctrl+G folder, Ctrl+B favourite; Ctrl+S/Ctrl+F left unbound for a release (owner decision); in-app manual, 08-games.md, empty-library hint ("press s" -> Ctrl+R) |
| EF-006 | fixed | 17219c5, 3cb2c0a, 28b7a2b | Ctrl+Y added and hinted `c/^Y` in About, Lens, QR, Wi-Fi QR, Share, Connect pairing, task failure card, menu task view; Filer Ctrl+Y copies path(s); GTK Filer Ctrl+C = copy files documented as the one exception |
| EF-007 | fixed | 76b79e5 | Notify Restore -> Ctrl+Z; Greeter settings Reset -> Ctrl+U (still confirm-gated); VPN reveal -> Ctrl+T (Ctrl+U/W/A/E are Input edit keys); Games folder -> Ctrl+G |
| EF-008 | fixed | 3cb2c0a, 3411606 | Wi-Fi Share QR -> Ctrl+S (the browse screen's share); Connect pairing QR (same deviation) -> Ctrl+K; Ctrl+Q left unbound |
| EF-009 | needs-decision | - | A generic `?` overlay needs a new modal layout and a filter-empty guard the `App` cannot see (type-to-filter owns `?`); question: approve R23's `?` help surface (design gate) and its trigger key? |
| EF-010 | skipped | - | Deferred to R22 (naming) per orchestrator |
| EF-011 | fixed | 44ee895 | ALL CAPS `X // Y` card titles in Cassette, Welcome, REC HUD -> sentence-case context; Waybar tooltip brand kept; test in tests/keys.rs |
| EF-012 | fixed | 3205265 | setup/mod.rs marks and compact chips + games.rs arrow use Muted / SelectionText / SelectionDim; inactive chip on Bg; `colours.rs` fails on `ColorRole::Dim` outside design.rs |
| EF-013 | partial | 04d1d7c | Unified "Clipboard is empty · <next step>" (connect x2, translate, vpn) and "drives" in Format/Swap; test bans old spellings. The shared `EmptyState{what,next}` helper is design-gated (roadmap 🎨): needs-decision on adopting it |
| EF-014 | fixed | 96170f5 | All `KeyHint` `Ctrl+X` keys -> `^X` (prose keeps Ctrl+X); 26 snapshot key-bar rows recomputed with a Python port of `draw_keybar` (verified to reproduce every pre-change row first); test fails on `Ctrl+` in a hint key |
| EF-015 | partial | 95c2f11 | Stale "Alt combinations" comment fixed. Adding Tab/Space pad actions needs an arm in `gamepad.rs::send_action` (exhaustive match, desk-resident's file) and a button choice: needs-decision "which pad button sends Tab (row actions), and may gamepad.rs gain the arm?" |
| EF-016 | fixed | 28b7a2b | Filer Esc: clear visible filter, then selection; never closes (documented in 10-files.md + AGENTS) |
| EF-017 | partial | dff133d | Games hero names the exit per host ("Leave: Ctrl+Q, or hold Select+Start" / "Leave: Esc · F1 opens RetroArch's menu"); 08-games.md. The 3 s in-game toast in host.js is a new visual in the game window: needs-decision (design gate) |
| EF-018 | skipped | - | Folding `search_focused`/`filtering` into the phase enums touches ~30 `self.phase = *return_to` transitions under borrow patterns; too risky without a compiler. Recommend a compiled follow-up with one `set_phase` |
| EF-019 | partial | 561d5c6, 1d48d17 | Palette rows `sysmon` (btop) and `layout-next` (bar-key next) + unit test + 02-menus.md + AGENTS rule. Unifying Waybar RMB semantics is a product decision: needs-decision "RMB = stop/disconnect/settings of the same thing, including brand (foot) and bluetooth (raw bluetoothctl)?" |

New checks (REPORT §6):
- `hayato-ui/tests/colours.rs::the_raw_dim_role_is_only_named_in_the_design_module`.
- `hayato-cli/tests/keys.rs`: Ctrl+C hinted only as cancel/close; copy only on Ctrl+Y; Ctrl+R/Q/S/Y verb table;
  no `Ctrl+X` in key-bar keys; every hinted `^X` has a `Char('x')` in its module's folder; card titles not
  ALL CAPS / `//`; empty-state vocabulary. One listed exception: the greeter's `^R` reboot pill (confirm-gated).

Docs: manual 03 (new "Keys inside every window" section + QR paragraph), 02, 04, 05, 08, 10.
AGENTS.md: rule 9 (colours.rs check), 14/15 (Games keys), 19 (`c/^Y`), Navigation rule 4 (verb table,
`^X` notation, Filer Esc, no bar-only function, keys.rs).

## Commands run
- No Rust toolchain on host: nothing compiled or run with cargo.
- Python dry-run of the keys.rs rules over hayato-cli/src (518 hints, 92 card titles): 0 violations.
- Python port of `draw_keybar` reproduced all 26 affected pre-change snapshot rows exactly before rewriting them;
  line widths verified (80/152, or trimmed rows in files.rs-style snapshots).
- No shell scripts or Python scripts touched (no `bash -n` / unittest needed).

## CI must verify (uncompiled Rust)
- `cargo test --workspace --all-targets`, especially: `hayato-cli/tests/keys.rs` (new, string parser), `screens.rs`
  /`files.rs`/`pickers.rs` snapshots (hand-updated key bars: notify, vpn-form, display, software-updates are the
  overflowing 80x24 rows), `hayato-ui/tests/snapshots.rs` task-failed, `colours.rs`.
- Compile of the copy-alias match arms (`KeyCode::Char('c' | 'y') if ...`) in share/screen.rs, menu/screen.rs,
  net.rs, and `hayato-filer` Esc/Ctrl+Y branch (GTK: `FlowBox::unselect_all`, `ListBox::unselect_all`,
  `WidgetExt::is_visible`).
- Greeter settings unit test now presses Ctrl+U for reset.

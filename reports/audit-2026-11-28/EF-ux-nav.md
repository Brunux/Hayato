# Lane EF - UI/UX consistency + navigation and shortcuts (read-only audit, 2026-11-28)

Scope read: desktop/AGENTS.md invariants 0,1,5,9,11,12,18,19,20,21 and "Navigation, Shortcuts & Control Continuity";
evidence/keymap.csv, surfaces.csv, check-system.txt; Rust TUI sources under desktop/rust/crates; hayato-filer,
hayato-games; waybar config; Sway config; keyd maps of google-asurada and google-kukui; manual pages 01-10.
No builds, no live desktop interaction. Theme contrast numbers were computed from the built-in TOML palettes with
the same derivation as `hayato-theme/src/theme.rs:255-280` (approximation where a role is derived).

## Checked and clean (no finding)

- Rule 1 (zero Alt bindings): all ~60 `KeyModifiers::ALT` sites are pass-through guards (`!alt`, `if alt { return Continue }`,
  `intersects(CONTROL|ALT)` early-outs). No TUI, GTK Filer, hayato-games or `send_alt` real Alt binding exists
  (`hayato-ui/src/widgets.rs:2382`, `connect/screen.rs:1612`, `games.rs:795` all return early).
- Rule 0/`Color::Rgb` only in design.rs: no raw colours in hayato-cli/-ui/-cassette (only `spike-sixel`, not shipped).
  hayato-games `theme-default.css` hex values are the documented Tokyo Night fallback.
- Rule 11 modals: games options (`games.rs:1128`), cassette confirms/device picker (`screen.rs:3558-3583`) replace the body.
- Hardcoded widths: no `Constraint::Length/Min >= 45`, no `width >= 100`; widest threshold is `width >= 60` (colour, notes).
- Sway: no duplicate key chords; keyd `[control+alt]` layer does not collide with any `$mod+Ctrl+1..0/BackSpace/F6/F7` bind.
- keyd: asurada and kukui layers are byte-identical apart from `[ids]` and comments; difference is hardware-justified.
  The dual Search route (keyd `[alt] leftmeta=f20` plus sway `--release Super_L+Mod1`) is documented in
  `home/.config/sway/config:35-45` and is intentional.
- hayato-games swallowing Esc (`hayato-games/src/app.rs:230-232`) is a documented decision (Ctrl+Q / Select+Start exit).
- Filer duplicate bindings F9/Ctrl+B, F5/Ctrl+R are documented in `10-files.md:46-47`; not a bug.

## Findings

### EF-001 Welcome window and README advertise Alt+Ctrl+K, which is not bound
- Severity: P1
- Confidence: confirmed
- Where: desktop/uis/sway/files/home/.config/bin/hayato-welcome:38; desktop/uis/sway/README.md:547,552,591
- Evidence: welcome text says `Alt+Ctrl+K  every key binding, generated live from Sway`. `grep -i 'mod+ctrl+k'` over etc/sway and
  config.d finds nothing; the real binding is `bindsym $mod+slash ... hayato-keys` (24-keys.conf:12); manual 02/03 say `Alt+/`.
  check-system.txt:299 already FAILs `welcome window text lacks: Alt+/`.
- Failure scenario: first boot, the one-time Mission Briefing tells the user "Alt+Ctrl+K lists every key"; pressing it does
  nothing, and the briefing never shows again.
- Fix direction: change the three strings to `Alt+/` (the check is right, the text is wrong); AGENTS rule to add: welcome/README key
  lists are generated from or tested against 24-keys.conf.

### EF-002 Manual 07 documents scratchpad keys that do not exist; check asserts the same stale keys
- Severity: P2
- Confidence: confirmed
- Where: usr/share/doc/hayato/07-agents.md:38; scripts/check-desktop.sh:3436-3439; etc/sway/config:208-215
- Evidence: doc says the scratchpad "moved to Alt+Ctrl+grave (show) and Alt+Shift+grave". Config still has
  `$mod+minus scratchpad show` / `$mod+Shift+minus move scratchpad` and its comment says "Alt+minus and Alt+Shift+minus";
  the check greps `bindsym $mod+Ctrl+grave scratchpad show` in 24-keys.conf (absent) -> check-system FAIL line 377.
- Failure scenario: a user following 07-agents.md presses Alt+Ctrl+grave to recover the hidden window: nothing happens.
- Fix direction: decision - the config is the source of truth (Alt+minus works and is documented in the config); fix the
  manual and the check. If the move to grave was intended, bind it and remove the minus pair (single binding per action).

### EF-003 Five check-system FAILs are a stale probe (`menu --rows` lists only the root), not missing rows
- Severity: P2
- Confidence: confirmed
- Where: scripts/check-desktop.sh:73 (MENU_ROWS), 1633-1635, 2174-2175, 2815-2818, 3660-3677; menu/mod.rs:100-135, menu/table.rs:893-940
- Evidence: `hayato menu --rows` prints the 40 Root rows; `hayato menu palette --rows` adds camera, vnc, ssh, dns, tz, clean,
  swap, format, install, suspend, hibernate, media, qr (PALETTE_EXTRA). The FAILed keys (camera ssh qr dns media vnc tz clean swap
  install kill suspend hibernate) are all in the palette. `BAR_MENU_KEYS` (table.rs:893) already says they must be reachable in
  ROOT or PALETTE_EXTRA and has a unit test. (`kill` is on Root at table.rs:797 only after a version bump; the probe's
  expectation list is older than the table.)
- Failure scenario: release gate stays red (9 FAIL) for a non-defect, so a real regression is masked ("alarm fatigue").
- Fix direction: MENU_ROWS must be `hayato menu palette --rows` (or union of both) and the text "Alt+Space cannot open the
  webcam" reworded to "the palette". The config/table is right; the check is wrong.

### EF-004 QR key bar says `c/^C copy payload` but Ctrl+C cancels; strip says ^Y
- Severity: P1
- Confidence: confirmed
- Where: hayato-cli/src/system/qr.rs:244-245 (key bar), 196-198 (ActionStrip), 596-617 (handler)
- Evidence: key bar `KeyHint::new("c/^C", "copy payload")`; handler `if ctrl && Char('c'|'C') { return Outcome::Continue }`
  (process cancel) at 597, copy is only bare `c` or `Ctrl+Y`. The strip on the same screen shows `^Y Copy payload`.
- Failure scenario: user presses Ctrl+C as the key bar instructs -> the window is cancelled and the encoded code is lost.
  Rule 4 (`Ctrl+C` never copy) and rule 20 (one legend per device, both legends agree) are both violated.
- Fix direction: key bar `c/^Y copy payload`; drop `^C` hint; add a snapshot test that key-bar and strip keys appear in the handler.

### EF-005 Ctrl+S / Ctrl+F / Ctrl+R mean different verbs in Games vs the rest of the desktop
- Severity: P2
- Confidence: confirmed
- Where: system/games.rs:1317 (Ctrl+S rescan), 1313 (Ctrl+F favourite), games.rs:169 (Ctrl+R open folder); qr.rs:196 (Ctrl+S Save PNG);
  connect/screen.rs sync_chrome (Ctrl+S send); display.rs/vpn.rs (Ctrl+S save); clip.rs/notes.rs (Ctrl+S share);
  hayato-filer ui/mod.rs:763 (Ctrl+Shift+S share, Ctrl+F filter, Ctrl+R reload)
- Evidence: rule 4 says Ctrl+S = Share Sheet on browse screens (Save inside forms). Games, a browse screen, uses it for
  rescan; Ctrl+F is filter in Filer but favourite in Games; Ctrl+R is refresh in nine TUIs but "folder" in Games.
- Failure scenario: a user who learned Ctrl+S = share in Clipboard/Notes presses it on a game and silently rescans ~/Games;
  Ctrl+F in Games favourites instead of finding (the screen has a type-filter, so users expect find).
- Fix direction: Games: Ctrl+R rescan, Ctrl+S share (or none), Ctrl+B/Ctrl+D favourite, Ctrl+G reveal folder; update 08-games.md
  and the three pad F-keys' text. Add the verb table (below) to AGENTS.

### EF-006 "Copy" is Enter, Ctrl+Y, bare c or Ctrl+C depending on the screen (TUI and GTK)
- Severity: P2
- Confidence: confirmed
- Where: bare `c`: about.rs:808, connect/screen.rs:1704, lens.rs (hint), net.rs (WifiQr), qr.rs:612, ui/task.rs:1071;
  Ctrl+Y: emoji.rs, files/find.rs, about.rs:819, qr.rs:609, vpn.rs; Enter: clip.rs, colour.rs, keys.rs, notify.rs, calc.rs;
  GTK Filer ui/mod.rs:~870 `Ctrl+C` copies files and `Ctrl+Shift+C` copies the path
- Evidence: keymap.csv HINT rows (copy / copy hex / copy command / copy payload / copy URL) use five different keys.
  Rule 4: Ctrl+Y is the universal yank; Ctrl+C never copies. Filer binds Ctrl+C = copy file(s) (GTK convention) while
  Ctrl+Y does nothing there.
- Failure scenario: in Connect PairQr the only hinted copy is `c`, on a list screen with a filter (rule 3) `c` types a letter.
- Fix direction: keep Enter-as-copy only on pickers whose purpose is copying (clip, emoji, colour, keys) and say so in the key bar;
  everywhere else Ctrl+Y (bare `c` allowed only as an alias in non-filter detail views, never the hinted key).
  Filer: accept Ctrl+Y for copy-path; document that GTK Ctrl+C = copy files is a deliberate clipboard-convention exception.

### EF-007 Ctrl+R is "refresh" in nine screens and restore/reset/reveal/folder in four
- Severity: P2
- Confidence: confirmed
- Where: notify.rs:186 (Restore), greeter/settings.rs:169 (Reset defaults), vpn.rs:1547,1555 (reveal secret), games.rs:169 (folder);
  refresh/rescan: audio.rs, bluetooth.rs, clean.rs, display.rs, format.rs, kill.rs, media.rs, net.rs, places.rs
- Evidence: HINT rows list `Ctrl+R` as Rescan / Refresh / refresh streams / Restore / Reset defaults / reveal / folder; the same
  verb is also spelled both "rescan" and "refresh" (bluetooth "Rescan" vs kill "Refresh").
- Failure scenario: Greeter Settings: user presses Ctrl+R expecting a refresh and resets every setting to defaults
  (no confirm is visible in the hint). VPN form: Ctrl+R reveals a WireGuard private key on screen.
- Fix direction: reserve Ctrl+R for refresh (one word, "refresh"); move destructive/secret verbs to dedicated keys (Del, Ctrl+U).

### EF-008 Ctrl+Q is "QR code" in Wi-Fi but "quit" in Files and Games
- Severity: P2
- Confidence: confirmed
- Where: system/net.rs:1192-1195; hayato-filer ui/mod.rs (`Key::q` under ctrl -> window.close); hayato-games/src/app.rs:224
- Evidence: Wi-Fi list `Ctrl+Q -> run_strip_action("qr")`; Filer/Games Ctrl+Q closes the window; docs 08/10 teach Ctrl+Q = leave.
- Failure scenario: muscle-memory Ctrl+Q in Wi-Fi opens a QR view instead of closing; conversely users expect Ctrl+Q quit.
- Fix direction: Wi-Fi QR to Ctrl+Y/`Ctrl+K`; reserve Ctrl+Q for quit in any window that has it.

### EF-009 No in-window help key; `?` exists only in Cassette
- Severity: P2
- Confidence: confirmed
- Where: `Char('?')` only in hayato-cassette/src/screen.rs; no `KeyCode::F(1)` anywhere in hayato-cli/-ui; GTK apps have none
- Evidence: grep of `Char('?')`/`F(1)` over crates. Sway-level `Alt+/` shows Sway bindings only, not the window's keys.
  `/` as the search verb is hinted in Cassette, Learn, Software only; elsewhere typing filters (rule 3), which is consistent.
- Failure scenario: a user inside Settings/Places does not know their Ctrl chords; the key bar drops hints on 80 columns
  ("…") and there is no way to see the dropped ones.
- Fix direction: one `?` (when filter empty) / `Ctrl+/`-free: add `?` to `hayato-ui` App chrome that opens the key list
  for the active screen from its `keybar`+strip data; add to the canonical keymap and AGENTS.

### EF-010 Header subtitles disagree with the menu rows that open them
- Severity: P2
- Confidence: confirmed
- Where: places.rs:804,848 ("Eject Drives" vs menu "Eject drive", table.rs:636); format.rs:181,214 ("Format Studio" vs "Format a disk",
  table.rs:783); theme_picker.rs:323,1073 ("Theme & Appearance" vs "Theme Selector", table.rs:807); setup/mod.rs:184,214,1478
  ("Personal Setup Assistant" vs "Setup Assistant", table.rs:837); translate.rs:301,328 ("Translate Studio"); audio.rs:311,348
  ("Audio & Per-App Mixer"); qr.rs:235 ("QR code · Any text", a second `·` inside the surface slot); installer/mod.rs:34 ("System Installer"
  vs "Install Hayato")
- Evidence: rule 18 header is `<product> · <surface>`; all use product "Hayato" correctly, but the surface name is a different
  noun than the launcher row, mixing "Studio/Assistant/Selector" suffixes and Title Case.
- Failure scenario: user picks "Format a disk" and lands in "Hayato · Format Studio"; search/learn pages and docs name a third string.
- Fix direction: surface = the menu row label (or a single `Surface::name()` shared by table and header); a test that compares the two.

### EF-011 Card titles in ALL CAPS with `//` repeat the surface name (Cassette, Welcome, REC HUD)
- Severity: P2
- Confidence: confirmed
- Where: hayato-cassette/src/screen.rs:2928,3583,3637,3667,3679,3765; system/welcome.rs:754,834,1042; system/studio/hud.rs:152
- Evidence: 12 `draw_card` titles like `CASSETTE // MINI`, `CASSETTE // KEYMAP`, `REC // LIVE HUD`, `MISSION LAUNCHPAD` while the other 63
  card titles are sentence case and (rule 18) must be the context, never the surface's own name; header already says
  `Hayato · Cassette`.
- Failure scenario: on Cassette the header and card both say "Cassette"; at 80x24 the uppercase `//` titles are the widest card
  strings (`AUDIO OUTPUT // SPOTIFY CONNECT`, 30 cols) and truncate the card rule.
- Fix direction: card title = context ("Keymap", "Audio output"); keep the `//` brand only in the tooltip/welcome banner.

### EF-012 Setup assistant (compact layout) draws raw Dim and Accent-on-Selection text; 1.0-2.2:1 on several themes
- Severity: P1
- Confidence: likely
- Where: hayato-cli/src/system/setup/mod.rs:1092,1095 (`ColorRole::Dim` marks), 1228-1233 (chip fg Dim on SurfaceAlt / Accent on Selection);
  system/games.rs:1186 (Dim arrow)
- Evidence: rule 9: widgets never draw raw `Dim`; `TextStyle::Dim` is `Muted` (4.5:1). `Dim` has no floor (`theme.rs:317`: "dim is
  deliberately not here") and is derived as `fg.mix(bg,0.42)`. Computed dim vs surface_alt: catppuccin-latte 2.2, lumon 2.2,
  flexoki-light 1.4, tokyo-night 1.5, solarized 1.0, rose-pine 1.0, one-dark 1.0 (dim vs bg: 2.0-3.8). The unselected step chip
  `1`..`8` numbers are Dim on SurfaceAlt.
- Failure scenario: Personal Setup Assistant at 80x24 (`!layout.wide` path) on solarized/rose-pine/one-dark: the inactive step tabs
  and pending/skipped marks are effectively invisible; state is shown by a glyph in an unreadable colour.
- Fix direction: use `TextStyle::Dim`/`SelectionText` for chips and marks; add the "no `ColorRole::Dim` outside design.rs" case to
  `tests/colours.rs`. (Verify numerically with `every_builtin_theme_clears_the_derived_floors`.)

### EF-013 Empty/error states use five separators and two vocabularies
- Severity: P2
- Confidence: confirmed
- Where: "Clipboard is empty" - connect/screen.rs:1013 ("Clipboard empty — ..."), 1233, translate.rs:372 (em dash), qr.rs:767 (`·`),
  vpn.rs:1659 (parentheses); disks vs drives - format.rs:216,428 and swap.rs:924 ("removable disks") vs places.rs:850,1020,1083
  ("removable drives"); notify.rs:348,367 ("history is empty" vs "Nothing in notification history yet"); files/browse.rs:249 ("No files found" with next-step hint) vs remind.rs:499 ("No reminders waiting", no hint)
- Evidence: same state, 4 wordings; only some name the next step (rule 19: a dead end offers the next step). `—`, `·` and `( )` are
  all used as the "then" separator; the house style elsewhere is `·`.
- Failure scenario: dead end on Reminders/Format with no action shown; support text cannot be searched consistently.
- Fix direction: one `EmptyState{what, next}` helper in hayato-ui producing `<What> · <next step>`; "drives" for hardware nouns.

### EF-014 Key-hint notation mixes `^X` (about 58 sites) and `Ctrl+X` (59 sites), sometimes on one screen
- Severity: P2
- Confidence: confirmed
- Where: `^`: clip.rs (11), net.rs (7), studio/screen.rs (6), about.rs (6), games.rs (5), bluetooth.rs (5), greeter/screen.rs (4), qr.rs (3)...;
  `Ctrl+`: vpn.rs (10), display.rs (6), pkg.rs (5), places.rs (5), connect (4)...; mixed: qr.rs:196 (`^S`) vs 244 (`s/^S`),
  bluetooth.rs (ActionStrip `^R` vs key bar `Ctrl+R`, keymap.csv)
- Evidence: key bar and strip of the same Bluetooth/Clean/Net screens use different glyphs for the same key; `^` is not
  explained anywhere. Rule 20: one legend per device.
- Failure scenario: beginner reads `^S` and `Ctrl+S` as different keys; at 80 columns `Ctrl+` costs 4 extra cols per hint, so
  the final hint (the way out) is dropped first on `Ctrl+` screens.
- Fix direction: pick `^X` for key bars and `Ctrl+X` only in prose (or reverse); centralise in `KeyHint::ctrl('s', ...)`.

### EF-015 gamepad: stale Alt comment, and no Tab/Space/Del so row actions are unreachable from the pad
- Severity: P2
- Confidence: likely (comment confirmed; reachability suspect)
- Where: hayato-cli/src/padmap.rs:24-27 (comment) vs 74-83; padmap.rs `Action::ALL`; system/games.rs:790-822
- Evidence: comment says "the last three are Alt combinations"; code injects F21/F22/F23. Pad actions are Up/Down/Left/Right/Enter/Escape +
  Options/Manual/Folder; there is no Tab, Space, Delete or PgUp/PgDn. F21-F23 are read only by Games (pad_key); every other screen
  ignores them (rule 1 note).
- Failure scenario: from the pad alone you cannot open the row-actions menu (`Tab`), the Share Sheet or Delete in Notes, Clip,
  Notify, Places; Settings section jump (`[`/`]`) is also unreachable. Touch has ActionStrip, keyboard has chords; pad is a third
  incomplete path.
- Fix direction: fix the comment; add `Tab` (row actions) and `Space` as pad actions and wire F21-F23 or Tab into `hayato-ui` App so
  every screen shares them (decide: AGENTS rule "pad reaches every Enter/Tab/Esc action").

### EF-016 Filer: Esc does nothing in the main view; a visible filter is cleared only while its entry has focus
- Severity: P2
- Confidence: suspect
- Where: hayato-filer/src/ui/mod.rs:730-745 (Esc only inside entries), 753, 800 (quick look/properties)
- Evidence: `handle_key` handles Escape for path entry, filter entry, quick look, properties; no other Esc branch; after Enter in
  the filter entry the focus returns to the canvas with the filter still shown.
- Failure scenario: filter "doc" applied, press Esc -> nothing; rule 4 ladder (clear filter -> close window) is not met, and the
  window only closes via Ctrl+Q/Ctrl+W.
- Fix direction: Esc = clear filter -> clear selection -> (no close in a multi-tab file manager is acceptable, then document).

### EF-017 Exit key of a game depends on the host (RetroArch Esc, web host Ctrl+Q) with no on-screen legend
- Severity: P2
- Confidence: suspect
- Where: usr/share/doc/hayato/08-games.md:229 (Escape leaves) vs 263 (Ctrl+Q leaves); hayato-games/src/app.rs:230; host.js:57
- Evidence: RetroArch path: "F1 opens menu; Escape leaves the game"; hayato-games web host: "Escape belongs to the game".
  The library's key bar has no exit-key hint once a game window has taken focus.
- Failure scenario: user starts a web game, presses Esc (as in every other window and in RetroArch) -> nothing; no visible way out
  except Ctrl+Q / holding Select+Start 600 ms / Alt+q.
- Fix direction: show a 3 s "Ctrl+Q to leave" toast when a web game starts (host.js), and list both exits in the library detail card.

### EF-018 Mode bools beside a phase/focus enum: Software `search_focused`, Learn `filtering`
- Severity: P2
- Confidence: suspect
- Where: system/software/mod.rs:192 (set at 1029,2103-2155,2441,2490) beside `phase: Phase` (99); system/learn.rs:153
  (set 352,1468,1496,1633-1690) beside `tab: SidebarTab`, `focus: FocusPane`; installer/ui.rs:255 `show_log_full`
- Evidence: rule 12 forbids a bool for "which mode". Software/Learn each have a mutually exclusive "typing into the search/filter"
  state tracked by a separate bool, set/cleared in 10+ places.
- Failure scenario: a missed `search_focused = false` on a phase change leaves the list swallowing hotkeys `1..4`/`/` (guard in
  software/mod.rs:2152 depends on that flag).
- Fix direction: fold into `Phase::Search`/`Input::Filtering` and clear on transition in one `set_phase`.

### EF-019 Waybar right-click semantics are inconsistent; two functions are bar-only
- Severity: P2
- Confidence: confirmed
- Where: waybar/config.jsonc: 78,85 (brand RMB = foot), 126-127, 139 (sysmon RMB = ncdu), 191 (cassette RMB toggles window),
  232,241,268,277 (RMB = stop/disconnect/eject-list), 258-259 (bluetooth RMB = raw `bluetoothctl` in a terminal), 305 (network RMB = VPN)
- Evidence: RMB means "secondary action" (stop, disconnect), "other surface" (VPN from network), or "raw terminal" depending on
  the module. Keyboard reachability: system monitor (`btop`, left click on sysmon) and keyboard-layout cycle (`bar-key next`,
  `custom/keyboard-layout` on-click, config.jsonc:249) have no Sway chord and no menu row (Settings row only at settings.rs:111).
- Failure scenario: keyboard-only or touch user cannot cycle layouts in one step or open the system monitor; right-clicking the
  network pill opens VPN, not network options.
- Fix direction: rule - RMB = "stop/disconnect/settings of the same thing"; add `Alt+Ctrl+Shift+...`-free palette rows for btop and layout.

### EF-020 `00-logo-key.conf` is included twice and the `$mod` comments contradict each other
- Severity: P2
- Confidence: confirmed
- Where: etc/sway/config:12-16 (`set $mod Mod4`, then `include 00-logo-key.conf`), config:257 (`include /etc/sway/config.d/*`),
  config.d/00-logo-key.conf:1-7
- Evidence: line 11-15 comments say "Alt is the modifier" right under `set $mod Mod4`, and 00-logo-key.conf runs again via the glob.
  Works (last `set` wins) but swaymsg `-t get_config` shows both.
- Failure scenario: a contributor who edits line 12 sees no effect; a second `set` after later includes could silently flip the modifier.
- Fix direction: define `$mod Mod1` once in 00-logo-key.conf, remove the Mod4 default or the glob duplicate; add check that only one `set $mod` is effective.

### EF-021 keyd comments still point to rofi-files and an inert `[main] f1..f10` block
- Severity: P2
- Confidence: confirmed
- Where: devices/devices/google-asurada/files/etc/keyd/default.conf:25-26,131-137; google-kukui default.conf:16-17
- Evidence: comments say Alt+Search runs "rofi-files --search"; sway runs `hayato-files --search` (`home/.config/sway/config:44-45`).
  The `[main] f1 = back ... f10 = volumeup` lines are declared inert for both boards. No behavioural difference between boards.
- Failure scenario: none at runtime; a maintainer debugging Alt+Search follows the comment to a program that no longer exists.
- Fix direction: update comments; drop the inert lines or mark them parity-only (already stated for asurada, missing for kukui).

## Canonical keymap proposal

| Verb | One key | Notes / exceptions | Screens currently deviating |
|---|---|---|---|
| Quit window | `Esc` at top level (after unwind), `Ctrl+C` hard cancel | `q` only in non-filter detail views | Filer (Esc no-op, EF-016); Games web host (Esc swallowed, EF-017); Wi-Fi `Ctrl+Q`=QR (EF-008) |
| Back one level | `Esc` | ladder: clear filter -> sub-view -> parent -> close | qr Enter also dismisses; setup/installer use Esc=pause/exit (verbs vary: close/exit/hide/back) |
| Search / filter | type-to-filter in lists; `/` only on non-filter detail/reader views | `Ctrl+F` reserved for find, not favourite | Games `Ctrl+F` favourite (EF-005); Filer `Ctrl+F` filter (fine) |
| Help | `?` (filter empty) opens window keys | new, needs `hayato-ui` support | all screens except Cassette (EF-009) |
| Copy | `Ctrl+Y` | `Enter` copies only on copy-pickers (clip, emoji, colour, keys); never `Ctrl+C` | qr key bar `^C` (EF-004), bare `c` in about/connect/lens/net/task, Filer `Ctrl+C` (EF-006) |
| Save | `Ctrl+S` inside forms/editors | on browse screens `Ctrl+S` is Share, not Save | qr `^S` Save PNG, Games `^S` rescan (EF-005) |
| Share | `Ctrl+S` on browse/history/capture screens | Filer GTK uses `Ctrl+Shift+S` (documented) | Games, qr, connect(send) |
| Refresh / rescan | `Ctrl+R`, word "refresh" | destructive or secret verbs must not use it | notify (Restore), greeter settings (Reset), vpn (reveal), games (folder) (EF-007) |
| Next pane / section | `Tab` / `Shift+Tab`; `[` `]`; `Ctrl+1..N` | `Left`/`Right` between rail and list | pad cannot send Tab (EF-015) |
| Row actions | `Tab` opens the action menu | `Del` deletes | screens using bare letters on filter lists |
| Delete / forget | `Del` | `Ctrl+D` only as alias in the same screen | net `Ctrl+D` forget with `Del` also bound |
| Open options / manual | `Ctrl+O`, `Ctrl+M` (pad `F21`/`F22`) | pad F-keys are Games-only | all non-Games screens ignore F21-F23 |
| Quit hint glyph | `^X` in key bars, `Ctrl+X` in prose | | EF-014 |

## Handoffs

handoff: C rust - add a `tests/keys.rs` that parses every `KeyHint`/`ActionItem` key and asserts the handler consumes it (would have caught EF-004) and a "no `ColorRole::Dim` outside design.rs" case in `tests/colours.rs` (EF-012).
handoff: HI session/perf/DX/docs - fix EF-001/EF-002 (welcome, README, 07-agents) and the stale probe in scripts/check-desktop.sh (EF-002, EF-003); consider generating key lists in docs from 24-keys.conf.
handoff: B devices - EF-021 keyd comments (rofi-files) and the inert `[main] f1..f10` block.
handoff: D leaks/runtime - verify live that Alt+Search keyd F20 reaches sway as bare `F20` (keyd modifier-layer behaviour) and that Alt+minus toggles the scratchpad (EF-002); check Wi-Fi `Ctrl+Q` and QR `Ctrl+C` behaviour (EF-004, EF-008) and the Setup assistant at 80x24 on solarized/rose-pine (EF-012).

## Verification (orchestrator, 2026-11-28)
- EF-001 — Verdict: CONFIRMED, duplicate of HI-011 (same cause; HI-011 is canonical).
- EF-004 — Verdict: CONFIRMED (P1). qr.rs:245 hints `c/^C copy payload`, but qr.rs:597 returns `Outcome::Continue` for Ctrl+C so the shell closes the window (rule: Ctrl+C never copies; Ctrl+Y is the copy at qr.rs:609).
- EF-012 — Verdict: CONFIRMED rule-9 violation (P1): setup/mod.rs:1092,1095,1231 use raw `ColorRole::Dim`; contrast ratios are the lane's computation, not re-measured.

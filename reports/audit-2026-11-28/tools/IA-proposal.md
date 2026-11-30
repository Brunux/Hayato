# Hayato tool IA proposal (UI/UX Design Gate, 2026-11-28)

Design only. Inputs: `tools/catalog.md` (82 tools, C1-C15), `desktop/AGENTS.md` (inv. 0, 4, 5, 9,
11, 12, 18-21, Navigation), `menu/{table,screen,frecency,mod}.rs`, `hayato-ui` (`ListState`,
`Row::heading`, `ActionStrip`, `Confirm`, `Input`, `KeyHint`, `Density`), exemplars
`system/settings.rs` (rail + list), `share/screen.rs` (`SharePhase`), `studio/screen.rs`
(`StudioMode` + `StudioPhase`), REPORT §4/§5, EF-ux-nav, `evidence/keymap.csv` (sway rows).

## 0. What the data says (the problem, not the symptoms)

1. **The palette is not reachable.** `menu::entries(Surface::Root)` returns only the 40 `ROOT`
   rows. `PALETTE_EXTRA` (26 tools: VPN, DNS, SSH, Kill, Format, Swap, Free space, Time zone,
   Display, Setup, Installer...) is included only in `Surface::Palette`, and `hayato menu palette`
   has **no key, no Waybar click and no .desktop**. Typing "vpn" after `Alt+Space` finds nothing.
   About a third of the tool universe is CLI-only in practice. This is the main defect.
2. **The root is too long and has no real priority.** 40 rows + 6 headings = 46 lines against
   about 17 visible rows at 80×24. Wi-Fi, Bluetooth, Audio, Notifications and Themes take root rows
   *and* keys *and* Waybar clicks *and* Settings rows (C5). Meanwhile Find, Translate, Controller
   and Welcome have no row (§3.1).
3. **Siblings compete.** Five capture tools, three phone-transfer tools, four teaching tools and six
   session rows (C1, C2, C7, C12) all do one job each, with different names on every axis (§3.6).
4. **New user, empty frecency.** Usage data on the host is close to empty, so the structure has to
   work cold. Frecency should then adapt it (it is already guarded by `PROMOTE_AFTER = 3`).

## 1. Paradigm decision

| Model | Description | For | Against (from the catalog) |
|---|---|---|---|
| **A** Grouped root + palette (today) | 6 groups / 40 rows, hidden flat palette | No migration | Fails points 1 to 3 above. Adding a tool always adds a root row or hides it |
| **B** Intent verbs | Root = Capture / Share / Find / Create / Connect / Configure, each opening a verb picker | Matches how people phrase jobs | Most of the 82 tools are nouns (Wi-Fi, Calculator, Games). "Find" vs "Configure" placement is arbitrary, so every tool needs two clicks. A second level duplicates the filter, which already *is* the intent layer |
| **C** Hubs only | About 8 studio surfaces with tabs absorb everything | Collapses clusters C1/C2/C3/C7/C12 | Turning Calculator, Emoji or Wi-Fi into tabs of a "Toolbox" is a menu inside a window. It breaks the direct keys and the Waybar targets |
| **D** Hybrid: **one search, few hubs, curated root** | `Alt+Space` filter searches *everything* (tools, hub tabs, settings rows, apps, then Ask). The empty root shows 16 curated rows. Sibling clusters become hubs with tabs. Everything else is one row in **All tools** | Fixes point 1 with no new UI. Hubs remove real duplication only. Frecency adapts the root. Keyboard-first: one chord, then type | Needs a deep-link scheme (`--tab`) and an alias table, both cheap |

**Decision: D.** Reasons, tied to the data:
- The filter is already the intent layer. `ListState::ranked` plus frecency is B without a second
  level. Indexing all rows makes `Alt+Space` → type → `Enter` reach 100% of tools (today about 60%).
- Hubs only where the catalog shows true siblings: one job, shared output, and a code path that
  already cross-links. Capture carries Lens and Studio rows. Share already has Drop as a mode and
  an "Open Connect" target. Learn, Keys, About and Welcome all teach. Software and Packages both
  install. That gives 8 hubs. Single-purpose tools stay windows.
- The curated root teaches the desktop's shape (7 groups, 16 rows) in one screen at 80×24. A
  "directory" row (**All tools**) replaces the hidden palette, so a new user can browse what they
  cannot name.
- No new resident process (inv. 4): the index is static tables plus the `.desktop` scan that
  Applications already runs on open.

## 2. Tool map (all 82)

Codes: **ROOT** fixed root row · **HUB** root row that absorbs siblings · **TAB→X** becomes a tab
or mode of hub X · **ACT→X** becomes a row or row action inside X · **HOME→X** keeps its own window,
listed in All tools and deep-linked from Settings/hub X, no root row · **ALL** own window, All tools
plus search · **INT** handler, daemon or plumbing, no row (documented in 03/06) · **RETIRE**.
Old CLI names and argv0 symlinks **are all kept as aliases** (they cost one symlink). An old
`hayato menu <x>` resolves to `<hub> --tab <t>`.

| # | Tool | Decision | Canonical name / place | CLI (canonical; aliases kept) |
|---|---|---|---|---|
| 1 | Terminal | ROOT | Terminal | `foot` |
| 2 | Files (TUI) | **HUB** | Files · Browse / Find / Contents / Places | `hayato menu files [--tab]` |
| 3 | Filer (GTK) | ALL + ACT→Files ("Open in Filer") | Filer | `hayato-filer` |
| 4 | Find | TAB→Files | Files · Find | `menu files --tab find`; `hayato-find`, `menu find` |
| 5 | Grep | TAB→Files | Files · Contents | `--tab contents`; `menu grep`, `hayato-grep` |
| 6 | Open / View | INT | Open with (handler) | `hayato open`, `hayato-view` |
| 7 | File actions | ACT→Files (Tab row actions) | Files row actions | `hayato-file-actions` |
| 8 | Notes | ROOT | Notes | `menu notes` |
| 9 | Places & Drives (+Eject) | TAB→Files | Files · Places (Eject is a row action) | `--tab places`; `menu places [--eject]` |
| 10 | Download | ALL (Tools) | Download | `menu download` |
| 11 | Cassette | ROOT | Music (player: Cassette) | `hayato-cassette` |
| 12 | Games | ROOT | Games | `menu games` |
| 13 | Controller | TAB→Games | Games · Controller (+ Settings › Input row) | `menu games --tab controller`; `menu controller` |
| 14 | Gamepad daemon | INT | gamepad helper | `hayato gamepad` |
| 15 | Browser | ROOT | Browser | `hayato-browser` |
| 16 | Screenshot (Capture) | **HUB** | Capture · Shot / Record / Camera / Scan / Colour | `hayato capture [--tab]`; `menu capture`, `hayato-capture` |
| 17 | Studio (+HUD, Camera) | TAB→Capture (Record, Camera) | Capture · Record, Capture · Camera | `--tab record\|camera`; `hayato-studio`, `hayato-camera`, `menu studio` |
| 18 | Lens | TAB→Capture | Capture · Scan | `--tab scan`; `menu lens` |
| 19 | QR code | TAB→Share | Share · QR | `hayato share --tab qr`; `menu qr` |
| 20 | Share (+Drop) | **HUB** | Share · Send / Receive / Phone / QR | `hayato share [--tab]`; `menu drop` = `--tab receive` |
| 21 | Connect | TAB→Share (after R6/R13) | Share · Phone | `--tab phone`; `hayato connect` |
| 22 | Clipboard | ROOT | Clipboard | `menu clip` |
| 23 | Calculator | ALL (Tools) | Calculator | `menu calc` |
| 24 | Emoji | ALL (Tools) | Emoji | `menu emoji` |
| 25 | Colour | TAB→Capture | Capture · Colour | `--tab colour`; `menu colour`, `hayato-color` |
| 26 | Reminders | ALL (Tools) | Reminders | `menu remind` |
| 27 | Password | ALL (Tools) | Password | `menu:password` (gains `menu password`) |
| 28 | Translate | ALL (Tools) + ACT from Capture · Scan | Translate | `menu translate` |
| 29 | Media (MPRIS) | TAB→Music (P2); ALL until then | Music · Other players | `menu media` |
| 30 | Agent session | ACT→Agents (Enter on the default agent) | Agents | `hayato-agents --default` |
| 31 | Agents | **HUB** | Agents · Agents / Console / Local model | `menu agents [--tab]` |
| 32 | Ask | ROOT + filter fallback | Ask | `hayato ask` |
| 33 | Quake console | TAB→Agents | Agents · Console (drop-down) | `hayato quake` |
| 34 | Dictation | ALL (AI) | Dictation | `dictate` |
| 35 | Local model | TAB→Agents | Agents · Local model | `hayato-model` |
| 36 | MCP server | INT | MCP | `hayato mcp` |
| 37 | Settings | **HUB** (existing rail) | Settings · <section> | `menu settings` |
| 38 | Wi-Fi | HOME→Settings › Network | Wi-Fi | `menu wifi`; `menu net`, `bar-net` |
| 39 | Bluetooth | HOME→Settings › Network | Bluetooth | `menu bluetooth`, `bar-bt` |
| 40 | Audio output | HOME→Settings › Display & Sound | Sound | `menu sound`; `menu audio`, `bar-audio` |
| 41 | Themes | HOME→Settings › Appearance | Themes | `menu theme`, `hayato theme` |
| 42 | Notifications (history) | HOME→Settings › System | Notifications | `menu notify` |
| 43 | Notify daemon | INT | — | `hayato-notify`, `hayato notify` |
| 44 | Software | **HUB** | Software · Discover / Updates / Packages / Clean up | `menu software [--tab]` |
| 45 | Packages | TAB→Software | Software · Packages | `--tab packages`; `menu pkg` |
| 46 | Updates indicator | INT (bar → Software · Updates) | — | `bar-updates` |
| 47 | Developer | ALL (System) | Backup & Health | `menu backup`; `menu dev`, `hayato-dev` |
| 48 | Learn | **HUB** (renamed) | Help · Manual / Keys / Tour / About | `menu help [--tab]`; `menu learn` |
| 49 | Keybindings | TAB→Help | Help · Keys | `--tab keys`; `menu keys`, `hayato-keys` |
| 50 | About | TAB→Help | Help · About | `--tab about`; `menu about` |
| 51 | VPN | HOME→Settings › Network | VPN | `menu vpn` |
| 52 | DNS | HOME→Settings › Network | DNS | `menu dns` |
| 53 | Time zone | HOME→Settings › System | Date & time | `menu time`; `menu tz` |
| 54 | Display | HOME→Settings › Display & Sound | Displays | `menu display` |
| 55 | Remote Desktop (VNC) | HOME→Settings › Network | Screen sharing | `menu vnc` |
| 56 | SSH | HOME→Settings › Network | Remote login | `menu ssh` |
| 57 | Swap | HOME→Settings › System | Swap | `menu swap` |
| 58 | Format | ACT→Files · Places + ALL | Format | `menu format` |
| 59 | Free space | ALL (System) + Settings row | Free space | `menu clean` |
| 60 | Kill | ALL (System), renamed | Activity (processes, CPU, memory) | `menu activity`; `menu kill` |
| 61 | Window switcher | ALL (key Alt+Tab) | Windows | `menu window` |
| 62 | Applications | ALL (key Alt+d) + root search tier | Applications | `menu apps` |
| 63 | Run command | ALL (key Alt+Shift+d) | Run | `menu run` |
| 64 | Keyboard layout | HOME→Settings › Input | Keyboard layout | `menu layout` |
| 65 | Hayato Menu | the root itself | Menu (header `Hayato · Menu`) | `hayato menu`; `menu palette` = `menu all` |
| 66 | Setup Assistant | ALL (System) + first run + Help · Tour link | Setup | `menu setup` |
| 67 | Welcome / Briefing | TAB→Help (Tour); first card becomes Setup step 0 | Help · Tour | `menu welcome` → Setup / `--tab tour` |
| 68 | Installer | ALL (System) + **adaptive root row on the live image** | Install Hayato | `hayato installer` |
| 69 | Greeter | INT | Login screen | `hayato greeter` |
| 70 | Greeter settings | HOME→Settings › System | Login screen | `menu greeter` |
| 71 | Task view | INT | Task | `hayato task` |
| 72 | sysmon | INT (bar → Activity) | — | `hayato sysmon` |
| 73 | Lock | ACT→Power (first row) | Power · Lock | `sway-lock` |
| 74 | Screensaver | ACT→Power | Power · Screensaver | `hayato-screensaver` |
| 75 | Power | ROOT | Power | `menu power` |
| 76 | Suspend / Hibernate | ACT→Power (Hibernate hidden without swap) | Power · Suspend / Hibernate | scripts kept |
| 77 | Night light | HOME→Settings › Display & Sound | Night light | `night-light` |
| 78 | Tablet mode | HOME→Settings › Input; switch INT | Tablet mode | `tablet-mode` |
| 79 | OSD | INT | — | `osd` |
| 80 | Busy indicator | INT (documented in 03) | — | `busy` |
| 81 | Sway/Waybar plumbing | INT | — | — |
| 82 | tmux / lazygit / nmtui | tmux, lazygit: apps (Applications). **nmtui .desktop: RETIRE** (Wi-Fi row action "Open nmtui") | — | `nmtui` |

Tally: **16 fixed root rows** (15 tools + All tools). **8 hubs** (Files, Capture, Share, Agents,
Settings, Software, Help, plus Power as a list). **21 merges** (16 as tabs or modes: 4, 5, 9, 13, 17,
18, 19, 21, 25, 29, 33, 35, 45, 49, 50, 67; 5 as rows or row actions: 7, 30, 73, 74, 76). Filer
and Format also gain a row action but keep their windows. **16 HOME** (own window, homed in
Settings). **2 retirements** (the nmtui .desktop, and the hidden
palette surface, which becomes All tools). **0 CLI names removed.**

### Overlap clusters resolved
| Cluster | Resolution |
|---|---|
| C1 Capture | One **Capture** hub: Shot / Record / Camera / Scan / Colour. QR *making* moves to Share. Capture's duplicate OCR/QR/record rows are deleted, because the tabs own them. Scan hands off "Translate this" to Translate. One `screenshot` quick key survives (§5) |
| C2 Share | One **Share** hub: Send (LAN, LocalSend, direct QR) / Receive (was Drop) / Phone (was Connect, paired and encrypted) / QR. Servers start only while their tab is active or a pairing is live (inv. 4) |
| C3 Files | **Files** hub: Browse / Find / Contents / Places. Filer is the GTK window, an honest separate name, reached by Files' row action and Alt+Shift+f. File actions become Files row actions. Open is the handler |
| C4 Notes / Clip / Remind / Dictation / Ask | Kept separate (different stores and jobs). Ask becomes the **filter fallback** ("Ask Claude: <text>"). Copy is `Ctrl+Y` everywhere (R9) |
| C5 Settings vs pickers | Settings is the **home** of every system picker. Those pickers lose their root rows but keep keys and Waybar clicks. Each Settings row deep-links with the same name |
| C6 Software / Packages | **Software** hub, with Packages as a tab. The bar opens Software · Updates |
| C7 Setup / Welcome / Learn / Keys / About | **Help** hub: Manual / Keys / Tour / About. Setup stays a doer, reached from first run, Help · Tour and All tools |
| C8 Games / Cassette / Media | Music (Cassette) absorbs Media as "Other players" (P2). Games absorbs Controller |
| C9 sysmon / btop / Kill / Clean | **Activity** (renamed Kill) is the bar's left-click target. btop becomes an Activity row action. Free space stays |
| C10 Launchers | One search: root filter tiers = tools → hub tabs and settings → apps → Ask. Alt+d / Alt+Shift+d / Alt+Tab stay as the direct lists |
| C11 Network | All homed in Settings › Network. Keys only for Wi-Fi, Bluetooth and VPN. Connect moves to Share · Phone |
| C12 Session | One **Power** list: Lock, Suspend, Hibernate (only if swap exists), Screensaver, Log out, Reboot, Shut down. Lock and Screensaver lose their root rows |
| C13 Theme | One name, "Themes", on every axis. `Theme: <name>` rows are search-only (16 hits, not listed in All tools) |
| C14 Disks | Places is a Files tab, Format is its row action. Swap is homed in Settings › System. Free space, Installer and Backup & Health are in All tools › System |
| C15 Terminal-session | Quake becomes Agents · Console. Browser gets a root row. The tmux and lazygit apps stay |

## 3. Root menu

### 3.1 Groups and rows (empty filter)
| Group (`heading()` wide / `label()` gutter) | Rows | Detail (the row's second column) | Key |
|---|---|---|---|
| Recent / `recent` | 0-1 at 80×24, 0-5 at 152×45 (§3.2) | the row's home ("Settings › Network") | its key |
| Work / `work` | Terminal · Browser · Files · Notes | "a shell" · "the web" · "folders, search, drives" · "notes, ink, sign a PDF" | Alt+Enter · Alt+Shift+Enter · Alt+Ctrl+f · Alt+Shift+n |
| Capture & Share / `capture` | Capture · Share · Clipboard | "shot, record, camera, scan, colour" · "send, receive, phone, QR" · "paste history" | Alt+Ctrl+c · Alt+Ctrl+u · Alt+Ctrl+v |
| Play / `play` | Music · Games | "Cassette: library and Spotify" · "retro and HTML games" | Alt+m · — |
| AI / `ai` | Agents · Ask | "Claude Code, Codex, local model" · "one question, answered here" | Alt+Shift+a · — |
| System / `system` | Settings · Software · Help | "network, sound, look, input…" · "apps, updates, packages" · "manual, keys, tour, about" | Alt+o · — · Alt+/ |
| Session / `session` | Power | "lock, sleep, log out, shut down" | Alt+Esc |
| (no heading) | **All tools** | "every tool, by group (49)" | `End` |

16 fixed rows + 1 adaptive slot = **17 at 80×24 without scrolling**. Calculator, Emoji, Wi-Fi and
the others leave the root, but they keep their keys, Waybar clicks and search hits, and frecency
lifts them into Recent once used.

**Adaptive rows** (in the Recent slot, highest first): `Install Hayato` while running live
(`/run/live` probe already in Installer preflight), `Stop dictation` / `Stop recording` while
active (today's dictate label override), then frecency.

### 3.2 Recent (frecency) behaviour
- It shows only **promoted rows that are not already in the fixed root** (count ≥ `PROMOTE_AFTER`).
  The root never duplicates or reorders. Recent is where a person's deep tools surface (VPN,
  Calculator, Capture · Scan, Settings › Night light).
- Capacity = `capacity(height) - 16`, clamped to 0..5. At 80×24 normal that is 1. At 152×45 it is 5.
- **Cold start:** while frecency has no promoted row, the slot shows one non-selectable tip line
  (`Muted`, not a cursor stop, like a heading): "Type anything: a tool, a setting, an app or a
  question." It disappears for good after the first promotion.
- Migration: `frecency::load` maps old keys to new ones (`studio`→`capture:record`,
  `lens`→`capture:scan`, `pkg`→`software:packages`, `keys`→`help:keys`, ...) through the same
  alias table as the CLI. No `VERSION` bump, so history survives.
- While filtering, frecency stays the ranking boost it is today.

### 3.3 Headings (invariant 18 amendment)
- **Wide** (rows plus headings fit): one `Row::heading` line per group, as today.
- **Compact** (they do not fit): the group's `label()` is drawn in a 9-column `Muted` **gutter** on
  the group's first row. It is never a cursor stop or a click target, and it disappears when a
  filter is typed. This saves 7 lines, which is the difference between scrolling and not at 80×24.
- **Tablet density** at 80×24 (stride 2) scrolls: 8 rows visible, accepted in P0. A 2-column tile
  grid is P2 (Q5).

### 3.4 What the filter searches (the palette, absorbed)
Tiers, ranked by `ListState::ranked` plus frecency inside each tier:
1. **Tools**: 16 root rows + All tools rows (about 49 after merges).
2. **Deep links**: hub tabs (`Capture › Record`, `Files › Contents`, `Share › Phone`...) and the 54
   Settings rows (`Settings › Night light`). Each has `keywords` holding old names and brand names
   ("studio", "lens", "connect", "drop", "kill", "grep", "pkg", "palette").
3. **Applications**: `.desktop` entries, using the Applications scan, async on open (inv. 4).
4. **Themes**: `Theme: <name>` ×16.
5. **Fallback**: `Ask <agent>: "<filter>"` is always the last row once the filter is 3 or more
   characters, and the only row when nothing matches.

While filtering, each row shows its home in the detail column, so search teaches the structure.
`hayato menu palette` becomes **All tools** (`hayato menu all`): the same rows as tier 1, grouped
with headings (Work, Tools, Capture & Share, Play, AI, System, Session), and scrolling is fine
there. Checks: `hayato menu --rows` keeps printing the root, `--rows --all` prints every indexed
row (fixes EF-003/HI-010 at the source).

## 4. Naming

Rule: **one canonical name**. It is used identically in the menu label, the window header
`<Name> · <tab>`, the `.desktop` `Name=`, the manual heading and the Learn TOC. The CLI word may
differ (kept for compatibility) but is listed in the manual heading's first line. A single source
`hayato-cli/src/tools.rs` (`ToolId → {name, cli, aliases, keywords, group, home}`) feeds the menu
table, headers, `.desktop` generation check and Learn index.

| Today (label / header / .desktop / CLI) | Canonical | Header example |
|---|---|---|
| Screenshot / Screenshot / Screenshot, "Screenshot (area)" / capture | **Capture** | `Capture · Shot` |
| Studio, Camera (Studio Photo) / Studio / Studio, Camera / studio, hayato-camera | Capture · Record, Capture · Camera | `Capture · Record` |
| Lens / Lens / Lens / lens | Capture · Scan | `Capture · Scan` |
| Colour / Colour / — / colour, hayato-color | Capture · Colour | `Capture · Colour` |
| QR code generator / — / — / qr | Share · QR | `Share · QR` |
| Drop (Receive from Phone) / Share / — / drop | Share · Receive | `Share · Receive` |
| Connect / Connect / Connect / connect | Share · Phone | `Share · Phone` |
| Files, Files (window) / ? / Files, pcmanfm / files, hayato-filer | **Files** (TUI), **Filer** (GTK) | `Files · Browse`, `Filer · <folder>` |
| Search inside files / Search inside files / — / grep | Files · Contents | `Files · Contents` |
| (none) / Search / — / find | Files · Find | `Files · Find` |
| Places & Drives / … / — / places | Files · Places | `Files · Places` |
| Cassette / CASSETTE // … / Cassette / hayato-cassette | **Music** (player named Cassette in detail and keywords) | `Music · Library` |
| Media controls / … / Media / media | Music · Other players | `Music · Other players` |
| Learn / Learn · Field Manual / Learn / learn | **Help** · Manual | `Help · Manual` |
| Keybindings / Keys / Keybindings / keys | Help · Keys | `Help · Keys` |
| About / About / About Hayato / about | Help · About | `Help · About` |
| (none) / Mission Briefing / — / welcome | Help · Tour | `Help · Tour` |
| Packages / … / — / pkg | Software · Packages | `Software · Packages` |
| End a process / Processes / — / kill | **Activity** | `Activity · Processes` |
| Audio output / Audio & Per-App Mixer / Audio output / audio, bar-audio | **Sound** | `Sound · Output` |
| Themes, Theme Selector / Theme & Appearance / Themes / theme | **Themes** | `Themes · <theme>` |
| Time zone / Time zone / — / tz | **Date & time** | `Date & time` |
| Display arrangement / … / — / display | **Displays** | `Displays · Arrange` |
| Remote Desktop (VNC) / … / — / vnc | **Screen sharing** | `Screen sharing` |
| SSH / … / — / ssh | **Remote login** | `Remote login` |
| Auxiliary swap / … / — / swap | **Swap** | `Swap` |
| Format a disk / Format Studio / — / format | **Format** | `Format · <device>` |
| Window switcher / Windows / — / window | **Windows** | `Windows` |
| Setup Assistant / Personal Setup Assistant / — / setup | **Setup** | `Setup · Step 3 of 8` |
| Install Hayato / System Installer / Install Hayato / installer | **Install Hayato** | `Install Hayato · Disk` |
| Developer / … / Developer / dev | **Backup & Health** | `Backup & Health · Export` |
| (none) / Translate Studio / — / translate | **Translate** | `Translate` |
| Agent session, Agents, Local model, Quake / … | **Agents** · Agents / Console / Local model | `Agents · Console` |
| Greeter settings / … / — / greeter | **Login screen** | `Login screen` |
| Lock, Screensaver, Power, Suspend, Hibernate | **Power** (rows) | `Power` |
| Hayato Menu / Hayato / Hayato Menu | **Menu** | `Hayato · Menu` |

Unchanged: Terminal, Browser, Notes, Share, Clipboard, Calculator, Emoji, Reminders, Password,
Download, Games, Ask, Dictation, Settings, Wi-Fi, Bluetooth, VPN, DNS, Notifications, Software,
Free space, Keyboard layout, Night light, Tablet mode, Applications, Run.

## 5. Global keys

### 5.1 Plan (frequency × urgency)
Tier 1 (2-key, daily or urgent): Alt+Enter Terminal, Alt+Space Menu, Alt+d Applications,
Alt+Tab Windows, Alt+q close window, Alt+o Settings, Alt+c Calculator, Alt+m Music, Alt+i
Capture · Scan, Alt+/ Help · Keys, Alt+Esc Power, Alt+` Agents · Console, Alt+, act on newest card.

Tier 2 (3-key, frequent or urgent mid-task):
| Key | Target | Note |
|---|---|---|
| Alt+Shift+Enter | Browser | keep |
| Alt+Ctrl+f / Alt+Shift+f | Files · Browse / Filer | keep |
| Alt+Ctrl+g | **Files · Find** (Ctrl+2 = Contents) | was Grep; one search key |
| Alt+Ctrl+c | Capture (last tab) | keep |
| Alt+Shift+s | quick shot: area → saved + copied, card offers Annotate/Share | the one no-UI shot |
| Alt+Ctrl+r | Capture · Record | keep (was Studio) |
| Alt+Ctrl+u | Share · Send | keep |
| Alt+Ctrl+v / Alt+Ctrl+e / Alt+Ctrl+t | Clipboard / Emoji / Translate | keep |
| Alt+Shift+n / Alt+Ctrl+n | Notes / Notifications | keep |
| Alt+Shift+a / Alt+Ctrl+x (hold) | Agents / Dictation | keep |
| Alt+Ctrl+w / Alt+Ctrl+b / Alt+Ctrl+a / Alt+Shift+v | Wi-Fi / Bluetooth / Sound / VPN | keep (urgent: meeting, headset) |
| Alt+Shift+t / Alt+Shift+w | Themes / next wallpaper | keep |
| Alt+Shift+/ | Help · Manual | keep |
| Alt+Ctrl+l / Alt+Shift+Esc | Lock / lock + suspend | keep |
| Alt+Shift+m, Alt+Shift+, , Alt+Ctrl+, | mic mute, dismiss newest/all | keep |
| Alt+Shift+e | Log out (via Power confirm) | keep (i3 reflex) |

Tier 4 (emergency only, as allowed): Alt+Ctrl+Shift+d panel rescue, Alt+Ctrl+Shift+t next theme.

**Freed (9):** Alt+Ctrl+m (Local model → Agents tab), Alt+Ctrl+d (Developer, rare), Alt+Shift+p
(Software, rare, the bar covers it), Alt+Ctrl+s and **Alt+Ctrl+Shift+s** (duplicate shots; the
second also broke the 4-key rule), Alt+Ctrl+Esc (suspend *without* lock, a security smell),
F20, Super_L+Alt (`files --search`), Super_L+Shift (Find). They stay **unbound for one release**,
so no muscle memory fires something new (Q4).

**Super_L tap** (the ChromeOS Search key) → **Menu** instead of Applications. Since R20 indexes
apps, the Search key becomes "search everything", which is what ChromeOS users expect. It is
documented as the hardware alias of Alt+Space, the one allowed duplicate.

**keyd / ChromeOS:** no proposed chord uses `$mod+Ctrl+1..0`, `$mod+Ctrl+Backspace`,
`$mod+Ctrl+F6/F7`. The top row is `[main]` media/brightness and `[meta]` F1-F10 (Search held). So
**F1 is not a usable help key** on Chromebooks, and there is **no Print key**: Alt+Shift+s is the
shot key and Print is only an extra alias on PC keyboards. Fixing the stale keyd comments is EF-021
(R18 adjacent).

### 5.2 In-window verb contract (REPORT §4, plus hub additions)
| Verb | Key | Pointer / touch | Pad |
|---|---|---|---|
| Back / close | `Esc` ladder: filter → sub-view → tab body → close | `‹` pill in strip | B (Esc) |
| Hard cancel | `Ctrl+C` (never copy) | — | — |
| Copy | `Ctrl+Y` | "Copy" pill | via row actions |
| Share | `Ctrl+S` (Save inside forms) | "Share" pill | via row actions |
| Refresh | `Ctrl+R` (never destructive or secret) | — | — |
| Row actions | `Tab` | long-press / right-click a row | **F21** (Options) |
| **Hub tab** | `Ctrl+1..N` direct; `Ctrl+PgDn/PgUp` next/prev; `[` `]` only on non-filter tabs | tab pill in the tab strip | **F23** next tab |
| **Help** | `?` with an empty filter (guarded like `+`/`-` in audio) | `?` pill | **F22** (Manual) |
| Delete | `Del` | — | via row actions |
| Quit GTK | `Ctrl+Q` | — | — |
| Hint notation | `^X` in key bars, `Ctrl+X` in prose | — | — |

Pad mapping F21/F22/F23 is handled in `hayato-ui` App for every screen (EF-015). Games keeps its
own meanings because it handles them first.

### 5.3 `?` help overlay
- **It replaces the body** (inv. 11). It is never a float. `Esc` or `?` returns.
- It is built **from data the screen already has**: the screen's `KeyHint` list (including hints
  the key bar dropped with `…`), its `ActionStrip` items, then two fixed sections from the
  contract table (Everywhere) and from the parsed Sway config filtered to this tool (Session: e.g.
  `Alt+Ctrl+c opens Capture`). There is no second hand-written list, so it cannot drift.
- Layout: 1 column at 80×24, 3 columns (This screen / Everywhere / Session) at ≥ 120 cols. The
  footer says "All keys: Alt+/ (Help · Keys)".

## 6. Discoverability

**First run (no new daemon):** greeter → first login → `hayato-welcome` opens **Setup**, whose
step 0 is the old Welcome card trimmed to three keys: `Alt+Space` everything, `Alt+/` keys,
`Alt+Enter` terminal. It also carries an "Install Hayato" call-out on live media. Setup's last step
ends on a **Done card** (inv. 19) offering "Take the tour" (Help · Tour, the old Briefing's 4 tabs)
and "Open the menu". The root's cold-start tip (§3.2) finishes the job. Fix the advertised
`Alt+Ctrl+K` → `Alt+/` everywhere (EF-001/HI-011).

**Alt+/ keys overview** = Help · Keys: grouped by the root groups (Work, Capture & Share, …), each
row "key · tool · what". A "Keys in this window" pointer to `?` sits at the top. It is generated
from the sway config (today's behaviour), and the freed and alias keys are listed nowhere.

**Waybar contract** (fixes EF-019, folds into R15 files): **left-click opens the tool on its tab,
right-click does the one quick action named in the tooltip.**
| Module | Left | Right |
|---|---|---|
| brand `H_` | Menu | All tools |
| network / bluetooth / pulseaudio | Wi-Fi / Bluetooth / Sound | toggle radio / toggle radio / mute |
| vpn / vnc | VPN / Screen sharing | disconnect / stop serving |
| connect | Share · Phone | stop listening |
| rec | Capture · Record HUD | stop |
| drives | Files · Places | eject all (confirm card) |
| cassette | Music | play/pause |
| updates | Software · Updates | refresh count |
| sysmon | Activity | Free space |
| battery / backlight | Power / Displays | Settings › Power & Idle / night light toggle |
| keyboard-layout | next layout | Settings › Input |
Tooltips name both: "Wi-Fi · left: networks · right: turn off".

**Manual** (`doc/hayato/`, the Learn TOC follows the root groups; each tool heading = its canonical name):
| Page | Covers (groups) |
|---|---|
| 01-welcome | first run, Setup, Help · Tour, Install Hayato |
| 02-menus | Menu, search tiers, Recent, All tools, Ask fallback, Applications, Run, Windows |
| 03-shortcuts | global keys, verb contract, `?`, pad, tablet, Waybar contract, busy/OSD |
| 04-software → **04-work** | Terminal, Browser, Notes, Clipboard, Tools (Calculator, Emoji, Translate, Reminders, Password, Download) |
| 05-system | Settings by section (+ every HOME tool), Software, Activity, Free space, Backup & Health, Power |
| 06-troubleshooting | unchanged, plus a table mapping old names to new |
| 07-agents | Agents (Console, Local model), Ask, Dictation, MCP |
| 08-games / 09-music / 10-files | Games (+Controller) / Music (+Other players) / Files hub, Filer, Format |
| **11-capture** (new) | Capture tabs, the quick shot key, REC HUD |
| **12-share** (new) | Share tabs, Phone pairing, LocalSend, QR |

Witness rule 2 in desktop/AGENTS.md says `01`–`07`. Amend it to `01`–`12`.

## 7. Wireframes

### 7.1 Root, 80×24, normal density (17 row lines, gutter headings, cold start)
```
 Hayato · Menu                                                 12:04 · 3 updates
 ───────────────────────────────────────────────────────────────────────────────
╭──────────────────────────────────────────────────────────────────────────────╮
│ › Type a tool, a setting, an app or a question                               │
│                                                                              │
│ recent    Tip: type anything. Tools, settings, apps, or ask a question.      │
│ work    ▌ Terminal         a shell                              Alt+Enter    │
│           Browser          the web                        Alt+Shift+Enter    │
│           Files            folders, search, drives              Alt+Ctrl+F   │
│           Notes            notes, ink, sign a PDF               Alt+Shift+N  │
│ capture   Capture          shot, record, camera, scan, colour   Alt+Ctrl+C   │
│           Share            send, receive, phone, QR             Alt+Ctrl+U   │
│           Clipboard        paste history                        Alt+Ctrl+V   │
│ play      Music            Cassette: library and Spotify        Alt+M        │
│           Games            retro and HTML games                              │
│ ai        Agents           Claude Code, Codex, local model      Alt+Shift+A  │
│           Ask              one question, answered here                       │
│ system    Settings         network, sound, look, input…         Alt+O        │
│           Software         apps, updates, packages                           │
│           Help             manual, keys, tour, about            Alt+/        │
│ session   Power            lock, sleep, log out, shut down      Alt+Esc      │
│           All tools ›      every tool, by group (49)                         │
╰──────────────────────────────────────────────────────────────────────────────╯
 Enter open · Tab actions · ? keys · Esc close
```
Filtering ("night"): gutter and tip vanish, rows show their home in the detail column:
`▌ Night light    Settings › Display & Sound` / `Themes: Nord … Theme` / `Ask Claude: "night"`.
Hit targets: a whole row (1 line normal, 2 lines tablet) via `ListState::hit_row`. The filter line
is a click target that focuses the input. The gutter and tip are inert.

### 7.2 Root, 152×45 (dual pane ≥ 84 cols; heading lines; detail pane reveals hub contents)
```
 Hayato · Menu                                                                                                                        12:04 · 3 updates 
 ───────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────
╭────────────────────────────────────────────────────────────────╮╭────────────────────────────────────────────────────────────────────────────────────╮
│ › Type a tool, a setting, an app or a question                 ││ Capture                                                                            │
│                                                                ││ shot, record, camera, scan, colour                                                 │
│ Recent ────────────────────────────────────────────────────    ││                                                                                    │
│   VPN              Settings › Network         Alt+Shift+V      ││ Inside                                                                             │
│   Calculator       Tools                      Alt+C            ││ ▌ Shot          area, window or screen; annotate          Ctrl+1                   │
│   Capture › Scan   read text, QR, translate   Alt+I            ││   Record        screen or area to a file, REC on the bar   Ctrl+2  Alt+Ctrl+R      │
│ Work ──────────────────────────────────────────────────────    ││   Camera        webcam video or a photo                    Ctrl+3                  │
│   Terminal         a shell                    Alt+Enter        ││   Scan          text (OCR), QR code, translate             Ctrl+4  Alt+I           │
│   Browser          the web                    Alt+Shift+Enter  ││   Colour        pick a pixel, copy its hex                 Ctrl+5                  │
│   Files            folders, search, drives    Alt+Ctrl+F       ││                                                                                    │
│   Notes            notes, ink, sign a PDF     Alt+Shift+N      ││ Quick key                                                                          │
│ Capture & Share ───────────────────────────────────────────    ││   Alt+Shift+S   area → saved and copied, no window                                 │
│ ▌ Capture          shot, record, camera, scan Alt+Ctrl+C       ││                                                                                    │
│   Share            send, receive, phone, QR   Alt+Ctrl+U       ││ Last                                                                               │
│   Clipboard        paste history              Alt+Ctrl+V       ││   Screenshot 11:52   ~/Pictures/Screenshots/2026-11-28-115201.png                  │
│ Play ──────────────────────────────────────────────────────    ││   Recording 09:10    ~/Videos/2026-11-28-091002.mp4 · 2:14                         │
│   Music            Cassette: library, Spotify Alt+M            ││                                                                                    │
│   Games            retro and HTML games                        ││ Manual: 11-capture                                                                 │
│ AI ────────────────────────────────────────────────────────    ││                                                                                    │
│   Agents           Claude Code, Codex, local  Alt+Shift+A      ││                                                                                    │
│   Ask              one question, answered here                 ││                                                                                    │
│ System ────────────────────────────────────────────────────    ││                                                                                    │
│   Settings         network, sound, look…      Alt+O            ││                                                                                    │
│   Software         apps, updates, packages                     ││                                                                                    │
│   Help             manual, keys, tour, about  Alt+/            ││                                                                                    │
│ Session ───────────────────────────────────────────────────    ││                                                                                    │
│   Power            lock, sleep, log out…      Alt+Esc          ││                                                                                    │
│                                                                ││                                                                                    │
│   All tools ›      every tool, by group (49)  End              ││                                                                                    │
│                                                                ││                                                                                    │
│                                                                ││                                                                                    │
╰────────────────────────────────────────────────────────────────╯╰────────────────────────────────────────────────────────────────────────────────────╯
 Enter open · → inside · Tab actions · ? keys · Esc close
```
`→`/`←` (master-detail contract; `Tab` stays row actions) moves focus into "Inside", and Enter opens that tab directly (`hayato capture --tab record`). The detail pane
comes from `tools.rs` (static) plus "Last" (two `stat`s of the newest files, read on selection,
not per frame). For a non-hub row the pane shows its home, keys and manual page only.

### 7.3 Capture hub (the merged C1)

Single state model (inv. 12), modelled on `StudioMode`/`StudioPhase`:
```rust
enum CaptureTab { Shot, Record, Camera, Scan, Colour }      // the tab strip; persisted as "last tab"
enum CapturePhase {
    Choose,                                    // the tab's option list (ListState)
    Countdown { remaining: u8, started: Instant },
    Picking { child: u32 },                    // slurp/grim/picker running: body says "Drag on the screen"; Esc kills it
    Result(CaptureOutcome),                    // Done/Failed card with next steps (inv. 19)
    Confirm(Confirm),                          // delete a recording or shot
}
enum CaptureOutcome { Image(PathBuf), Video(PathBuf), Text(String), Code(String), Colour(Rgb) }
```
Recording itself hands off to the existing LiveHud surface. The window closes on start (inv. 10).
No-filter screen, so single-letter hotkeys are allowed. They are not Alt: `a` area, `w` window,
`s` screen, `d` delay, `o` toggles options.

80×24:
```
 Capture · Shot                                                           ready 
 ───────────────────────────────────────────────────────────────────────────────
  [ Shot ]  Record   Camera   Scan   Colour                          ^1 … ^5
╭ What to capture ─────────────────────────────────────────────────────────────╮
│ ▌ Area             drag a box                                        a       │
│   Window           click a window                                    w       │
│   Screen           the whole output                                  s       │
│   In 5 seconds     then the area                                     d       │
╰──────────────────────────────────────────────────────────────────────────────╯
╭ Then ────────────────────────────────────────────────────────────────────────╮
│ ☑ Save to ~/Pictures/Screenshots    ☑ Copy    ☐ Annotate    ☐ Share after    │
╰──────────────────────────────────────────────────────────────────────────────╯
╭ Recent ──────────────────────────────────────────────────────────────────────╮
│   11:52  2026-11-28-115201.png                           1920×1080  412 KB   │
│   10:07  2026-11-28-100733.png                            640×380    58 KB   │
│   09:10  2026-11-28-091002.mp4                            2:14       38 MB   │
│                                                                              │
│                                                                              │
╰──────────────────────────────────────────────────────────────────────────────╯
 ‹ Back   Area   Window   Screen   Options   Share   ?
 Enter capture · ^1-5 tab · Tab actions · ^S share · ^Y copy · ? keys · Esc close
```
Focus order: tab strip → options list → Then → Recent (`↑↓` crosses cards. `o` jumps to Then.
`Ctrl+S`/`Ctrl+Y` act on the selected Recent item). At tablet density the Recent card shrinks
first and Then collapses to one summary line ("Save, copy · o to change").

152×45 (dual pane: tab body left, preview of selected Recent right):
```
 Capture · Scan                                                                                                                                   ready 
 ───────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────
   Shot    Record    Camera   [ Scan ]   Colour                                                                                        Ctrl+1 … Ctrl+5
╭ What to read ───────────────────────────────────────────────────────╮╭ Result ───────────────────────────────────────────────────────────────────────╮
│ ▌ Text in an area     OCR (tesseract), copied                 a     ││ Text · 3 lines · eng                                                    Done  │
│   QR code in an area  decode a code or link                    q    ││                                                                               │
│   Translate an area   OCR, then Translate                      t    ││ Meeting moved to 15:30, room B2.                                              │
│   Translate clipboard the copied text                          c    ││ Bring the signed PDF.                                                         │
│                                                                     ││ https://example.org/agenda                                                    │
│ Language   eng ▾                                                    ││                                                                               │
│                                                                     ││ Next                                                                          │
│ ╭ Recent reads ────────────────────────────────────────────────╮    ││   ^Y Copy     ^S Share     Enter Open link     t Translate     n New note     │
│ │   11:58  text   Meeting moved to 15:30…                      │    ││                                                                               │
│ │   11:20  QR     WIFI:S:Cafe;T:WPA;…                          │    ││                                                                               │
│ │   10:02  link   https://debian.org/…                         │    ││                                                                               │
│ ╰──────────────────────────────────────────────────────────────╯    ││                                                                               │
│                                                                     ││                                                                               │
╰─────────────────────────────────────────────────────────────────────╯╰───────────────────────────────────────────────────────────────────────────────╯
 ‹ Back   Text   QR   Translate   Copy   Share   ?
 Enter read · ^1-5 tab · → result · Tab actions · ^S share · ^Y copy · ? keys · Esc close
```
**Hit targets:** each tab pill is `label + 2` columns wide and one row high (two at tablet), hit
via its stored `Rect` (as Share's `controls`). Option rows are whole-line hits. The `ActionStrip`
is the pointer/touch path (inv. 20) and drops whole pills on narrow widths. The key bar keeps
`Esc close` last (inv. 9). Every state is a word: `ready`, `Picking…`, `Done`, `Failed`.
**Contrast:** only `Muted`, `Border`, `Selection*` and the lifted status roles are used, so all
16 themes pass the derived floors unchanged. The active tab is accent bar + bold + `[ ]`, never fill alone.

**Share hub** uses the same frame. `ShareTab { Send, Receive, Phone, Qr }`. Today's `SharePhase`
loses its `Receive` variant (now a tab) and keeps `Sheet | ActiveLan | DirectQr | ConfirmLargeZip`.
Phone embeds ConnectScreen's body unchanged behind the strip. Its TLS listener starts on tab entry
or when a pairing is live, and stops on window close unless paired (R6, R13 first).

## 8. Priorities and roadmap fit

**P0** (makes 100% of tools reachable; low risk): R20, R21, R22, and R9 extended.
**P1** (removes the duplication users see): R23, R24, R25, R26, R27, R28.
**P2** (polish): R29-R33, and the tablet tile grid.

Existing items this work rides on: **R9** gains the hub-tab keys and the `?` contract. Its
keymap-collision test also asserts "every freed key is unbound" and "one binding per action".
**R10** covers the tab strip and gutter colours (no `Dim`). **R14** consumes R20's
`menu --rows --all` instead of the stale probe (EF-003). **R15** shares `config.jsonc` with R28,
so land R15 first. **R6/R13** must precede R25 (Phone tab). **R7** sets the "server starts on
opt-in" pattern that R25 reuses. **R8** precedes R33 (pad keys).

All new items are in `desktop` (Brunux/hayato-desktop) unless noted, are one PR each, and carry
three witnesses.

| PR | P | Scope | Test / check witness | Manual | AGENTS.md rule | After |
|---|---|---|---|---|---|---|
| **R20 One search** | P0 | `tools.rs` registry; root filter indexes tiers 1-5; alias table (CLI, frecency keys); `menu all` replaces `palette` (alias kept); `--rows --all` | `tests/menu.rs`: every `PALETTE_EXTRA`/Settings row/hub tab is found from the Root surface by name and by each alias. `check-desktop.sh`: `hayato menu --rows --all` ⊇ catalog keys | 02 "Search finds everything" | "Every tool is reachable from `Alt+Space` by typing; nothing is palette-only" | — |
| **R21 Curated root** | P0 | 16 fixed rows, 7 groups, compact gutter headings, adaptive slot (Install/Stop/Recent/tip), All tools row | snapshots 80×24 and 152×45 normal+tablet: 80×24 normal shows all 16 without scroll; Recent never duplicates a root row; tip is not a cursor stop | 02 "The root menu" | inv. 18 amended (gutter at compact); "root ≤ 16 fixed rows; a new tool goes to All tools" | R20 |
| **R22 Canonical names** | P0 | label = header = `.desktop Name` = manual heading from `tools.rs` (§4 table, non-hub rows now) | `tests/names.rs`: for each ToolId, menu label, `Header` title and `.desktop Name=` are equal; `check-desktop.sh` greps manual headings | 06 old→new name table | "One name per tool, from `tools.rs`" | R20 (folds EF-010, EF-011) |
| **R9+ (existing)** | P0 | add hub-tab keys, `?` guard, `^X` notation, freed-key assertions | keymap-collision test as R9 + "freed keys unbound" | 03 contract table | Navigation §4 gets the Hub tab and Help rows | — |
| **R23 Help hub + `?` overlay** | P1 | Learn → Help (Manual/Keys/Tour/About); Welcome Briefing → Tour; `?` overlay in `hayato-ui` App from KeyHint+strip+sway data | `tests/screens.rs` renders Help tabs at both grids; `tests/help.rs`: overlay lists every hint the key bar dropped | 01, 03 | "`?` with empty filter opens the screen's keys; built from its hints, never hand-written" | R9, R22 (folds EF-001, EF-009, HI-011) |
| **R24 Capture hub** | P1 | §7.3: `CaptureTab`/`CapturePhase`; Studio/Lens/Colour bodies as tabs; delete duplicate Capture rows; LiveHud unchanged | snapshots per tab at both grids; `tests/capture.rs` phase transitions; `check-desktop.sh` `hayato capture --tab scan --rows` | new 11-capture | inv. 10 updated: "Capture owns shot/record/camera/scan/colour; one tab enum" | R9, R10, R21 |
| **R25 Share hub** | P1 | `ShareTab`; Drop → Receive tab; QR → tab; Connect → Phone tab; listeners scoped to tab or pairing | snapshots per tab; listener check (as R7): no LAN socket after closing Share unpaired | new 12-share | "One transfer hub; a listener lives only while its tab is open or a pairing is live" | **R6, R13**, R7 |
| **R26 Files hub** | P1 | Browse/Find/Contents/Places tabs; Format, File actions, "Open in Filer" as row actions; Eject as Places action | `tests/files.rs` tab hand-off; pickers render Places at both grids | 10-files | "Files is the one file finder; Filer is the GTK window" | R21 (folds EF-010 Find/Grep) |
| **R27 Global key cleanup** | P1 | §5.1: free 9, Super_L → Menu, re-point Alt+Ctrl+g/i/r to tabs, fix keyd comments | collision test: one binding per action, no 4-key except the 2 allowed, no keyd-swallowed chord | 03 regenerated | Navigation §2 lists the tiering rule (2-key = daily/urgent) | R9, R24, R26; devices part (EF-021) is a sibling PR in `devices` |
| **R28 Waybar click contract** | P1 | §6 table; tooltips name left and right | `check-desktop.sh`: every clickable module has both `on-click` and `on-click-right` or a documented "none" | 03 "The bar" | inv. 21 gains "left opens, right acts" | **R15** (folds EF-019) |
| **R29 Agents hub** | P2 | Console (Quake) and Local model as tabs; default-agent Enter | snapshots; check that scratchpad keys in 07 exist (EF-002) | 07 | "One agent hub; the console is its tab" | R22 (folds EF-002, HI-012) |
| **R30 Software absorbs Packages** | P2 | Packages tab; bar → Updates | snapshots; `menu pkg` alias test | 05 | — (covered by R20 alias rule) | R21 (folds EF-018 bools) |
| **R31 Activity + Music/Games tabs** | P2 | Kill → Activity (+btop action, bar target); Media → Music tab; Controller → Games tab | snapshots; sysmon click target check | 05, 08, 09 | "A bar indicator opens a Hayato window, never an external TUI first" | R28 |
| **R32 Manual and Learn TOC by group** | P2 | renames 04 → 04-work, adds 11/12, Learn TOC = root groups | `check-desktop.sh`: every ToolId has a manual heading equal to its name | all | Witness rule 2: pages `01`–`12` | R22-R26 |
| **R33 Pad reaches every verb** | P2 | F21 row actions, F22 help, F23 next tab in `hayato-ui` App | `tests/pad.rs`: each pad keysym maps to a handled verb on every screen in `screens.rs` | 03 "A gamepad" | inv. 15: "the pad reaches Enter/Tab/Esc/?/tabs on every screen" | R8, R23 (folds EF-015) |

Order: **R20 → R21 → R22** (P0, parallel with R9). Then R23 | R24 | R26 in parallel, then R27.
R25 waits on R6 and R13. R28 waits on R15. P2 follows. Every 🎨 item (R21, R23-R26, R28, R31)
already has this spec as its gate input. Each still needs its tab-level wireframes reviewed in the
PR's snapshots at 80×24 and 152×45 × normal and tablet × one dark and one light theme.

## 9. Open questions (owner)

1. **Plain names or brand names** (Cassette, Lens, Studio, Connect)? *Recommend plain labels*
   (Music, Capture · Scan, Capture · Record, Share · Phone). Keep the brands as search keywords
   and manual subtitles. New users search for jobs, not brands.
2. **Which is "Files": the TUI or the GTK Filer?** *Recommend the TUI is Files* (keyboard-first,
   in the root) and the GTK window is **Filer**. Filer stays the xdg directory handler, for drag
   and drop from the browser.
3. **Fold Connect into Share as the Phone tab?** *Recommend yes*, after R6/R13. One transfer hub,
   one listener policy, and the Connect spec moves from "Draft" to a Share sub-spec.
4. **Should the Search key (Super_L tap) open the Menu, and should freed keys stay unbound for a
   release?** *Recommend yes to both.* Old CLI names stay as aliases forever (one symlink each).
   Old `.desktop` names are removed in the same release.
5. **Tablet at 80×24: scroll or a 2-column tile grid?** *Recommend scroll in P0.* Tablet sessions
   are full-screen touch where 152×45 already fits. Revisit tiles in P2 only if field logs show
   compact tablet use.

## Owner decisions (2026-11-28)
- Naming: plain names everywhere (menu, header, .desktop, manual); brand names (Cassette, Lens, Studio, Connect) stay as search keywords and CLI aliases.
- Files: the TUI (`hayato menu files`) is **Files**; the GTK `hayato-filer` window is **Filer**.
- Connect folds into the Share hub as a **Phone** tab, only after R6 and R13 land.
- R5 sudo policy: passwordless sudo on the **live image only**; the installer sets the user's own password with normal (password-required) sudo; Settings warns before enabling SSH while the default password is set.
- Defaults accepted: Search key opens the Menu; freed chords stay unbound for one release; tablet 80x24 scrolls now, tiles in P2.

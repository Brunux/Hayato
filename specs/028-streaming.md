# Spec 028 — Streaming (DLNA/UPnP TV casting)

- **Status**: shipped (standalone `/usr/bin/hayato-streaming` in `0.8.0` with Wyzie/SubDL/OpenSubtitles wizard, 2-pane `SubtitleSearch`, `subtitle_history`, `Playing` split, `^O` file picker, `--file`, 96 tests, 44 snapshots, `13-streaming.md`, and `session-tools.sh` witness; LG webOS hardware playback report pending)
- **Phase**: 10 (plan §16)
- **Depends on**: spec 002 (design system), 004 (theme engine), 005 (TaskView / ActionRunner), 020 (frictionless UX), 027 (LAN server + share/connect patterns)
- **Model**: `claude-opus-5-5` (high) — new workspace crate, SSDP/SOAP/HTTP engine, session teardown; fallback `claude-sonnet-5-5` (specs/README.md §6)
- **Branch**: `spec/028-streaming`
- **Plan**: [`docs/plan-ui.md`](../docs/plan-ui.md) §16
- **Old paths**: none. Adds `hayato streaming` and the standalone `hayato-streaming` binary; no legacy script is replaced or kept.

## Problem

There is no way to send a local video or a URL from the Hayato desktop to a living-room TV without
a browser, phone app, or a shell pipeline of `python -m http.server` + hand-written UPnP calls.
The LG webOS TV on the LAN (`192.168.100.13`) already advertises `MediaRenderer` with
`AVTransport`, `ConnectionManager` and `RenderingControl` over SSDP, but no Hayato surface uses it.
The person needs one window that finds the TV, takes a file or URL, plays it (with remux/transcode
when the TV refuses the source), gives transport controls, and leaves **nothing running** when it
closes.

## Scope

**In (v1, P0):**

- `hayato streaming` (and `hayato-streaming`): a single-window studio that discovers TVs by SSDP on
  open (async, spinner, manual `Ctrl+R` rescan), lets the person pick a TV, choose a source —
  local file path (typed/pasted or one of the recent files) or `http(s)` URL — and cast it to
  `AVTransport` (`SetAVTransportURI` + `Play`).
- Engine: ephemeral LAN HTTP server with `Range` support; direct play when `ffprobe` says the
  file fits the TV; ffmpeg remux (video copy) or transcode (H.264 + AAC → MPEG-TS) fallback with
  progress and cancel; URL handed directly to the TV unless the proxy toggle is on.
- Playback controls: play/pause, stop, seek ±10 s, volume ±5, mute; transport state, position and
  volume shown from TV polling.
- Clean teardown: TV `Stop`, ffmpeg child killed, HTTP listener dropped and thread joined — no
  daemon, no lingering port, no stale process.
- CLI subcommands over the same engine: `discover`, `devices`, `status`, `play`, `pause`,
  `resume`, `stop`, `seek`, `volume`, `mute`.
- Recents (TVs, files, proxy toggle, last mode) in `~/.local/state/hayato/streaming.json` written
  atomically.

**Out (later or never):**

- Any resident daemon, tray/waybar module, or event subscription (GENA): state is polled while the
  window is open; `status` queries the TV directly.
- Chromecast, AirPlay, DRM, playlists/queues, subtitle sidecars (P2), manual TV IP entry and
  transcode-seek (P1), file picker and embedded-title DIDL polish (P1).
- Hardware video encoding, DLNA ContentDirectory browsing, casting from a phone to the laptop.

## Design

### 1. UX paradigm — studio, not wizard

**Chosen:** a single-window **studio / instrument panel** with a persistent TV rail, a phase-driven
main card and one legend (key band or ActionStrip). **Rejected:** a linear wizard (Pick TV → Pick
source → Wait → Remote) and a multi-window flow.

Why:

- The TV is *context*, not a step. It must stay visible when a source fails, a transcode starts,
  or the person wants to change channel. A wizard hides it behind Back/Next.
- Discovering, probing, remuxing, transcoding and connecting are **asynchronous states**, not
  user steps. A wizard would force Enter between machine states and make the transcode fallback a
  surprise popup.
- The remote is where people spend the time; it should be one keystroke from changing source
  (`x` stops back to Source with the draft kept) and one keystroke from choosing another TV (`t`).
- Source entry is the only input, so it is an inline form with a **mode chip row** (`File` | `URL`)
  rather than a separate screen. There is no focus ring in Source: the text field is always
  focused, recent files are direct shortcuts (`1`–`5` or click), so keyboard and touch both have
  one-step access.

Density rule: dual-pane at `area.width >= DUAL_PANE_MIN_WIDTH` (84, `system::split_panes`, never
`width >= 100`). At 80×24 everything collapses to one column: the TV list *is* the body while
choosing, and later phases pin a one-line TV context inside the card.

### 2. Chrome, layout and legends (inv 11, 18, 20)

- **Header:** `Hayato · Streaming` left; phase summary on the right as a word plus count/name
  (`⠋ 2 TVs`, `Source`, `Playing`). Card titles carry the context (`Source · Living Room TV`,
  `Now playing`, `Failed`).
- **Window:** `Shape::Studio` (`1140×740`); `desired_size()` always returns the shape size — no
  phase resizes the window.
- **Wide (≥84 cols):** left rail card `TVs` (30% width, min 32 cols) lists TVs with glyph, name,
  `ip · model` and an `on` marker on the active row; right card is the phase body. Rail stays
  visible in every phase; clicking a TV row in Source/Casting/Playing stops the current session
  first (same path as `t`).
- **Compact (<84 cols):** one card; `Discovering` / `ChooseTv` / `NoDevices` fill it with the TV
  list; `Source`, `Casting`, `Playing`, `Stopping`, `Failed` pin `TV  <glyph Name · ip>` as the
  first body line.
- **One legend per input device (inv 20):** keyboard shows the key band built from `keybar()`;
  after the last pointer/touch event the band is replaced by the `ActionStrip` pills until the
  next key. Never both at once.
- **Modal rule (inv 11):** help (`?` / `F22`) is the only overlay, built from `keybar()` and
  disabled (`allows_help_key() == false`) while the Source input is focused. No floats over the
  list.

### 3. Single `Phase` enum, ownership and transitions (inv 12)

```rust
pub enum Phase {
    Discovering,                          // SSDP M-SEARCH in flight; rows stream in as replies arrive
    ChooseTv,                             // scan settled (or entered early); TV list has focus
    NoDevices,                            // scan settled with zero MediaRenderers
    Source { mode: SourceMode },          // TV selected; inline File|URL form + recents
    Casting { step: CastStep },           // Probing → Serving → Remuxing/Transcoding → Connecting
    Playing,                              // AVTransport PLAYING/PAUSED/TRANSITIONING; transport live
    Stopping { then: AfterStop },         // bounded teardown in worker (Stop, kill ffmpeg, close listener)
    Failed { retry: RetryTarget },        // one clear error + where retry goes
}
pub enum SourceMode { File, Url }
pub enum CastStep { Probing, Serving, Remuxing, Transcoding, Connecting }
pub enum AfterStop { Source, ChooseTv }
pub enum RetryTarget { Cast, Source, ChooseTv }
```

`Screen::phase()` returns `Phase::name()` (`"discovering"`, `"choose-tv"`, `"no-devices"`,
`"source-file"`, `"source-url"`, `"casting-probe"`, `"casting-remux"`, `"casting-transcode"`,
`"casting-connect"`, `"playing"`, `"stopping"`, `"failed"`); every transition goes through one
`set_phase(next)` which logs `phase=<old> -> <new>` to `$XDG_STATE_HOME/hayato/state.log` when
`HAYATO_DEBUG_STATE=1`.

**State ownership:**

- `StreamingScreen` owns: `phase`, `devices: Vec<TvDevice>`, `tv_list: ListState`,
  `selected_tv: Option<String>` (UDN), `mode: SourceMode`, `input: Input`, `recent_cursor` (not
  needed; recents are digit shortcuts), `source: Option<Source>`, `transport: Transport`,
  `position`, `volume`, `muted`, `last_error: Option<StreamError>`, `recents: StoredState`,
  `cast: Option<CastSession>`, pre-formatted line buffers, and hit rectangles.
- `CastSession` (worker thread + `mpsc` sender) owns the HTTP listener thread, the ffmpeg child,
  the URL relay connection and the poll loop. It has exactly one `teardown()` (idempotent) called
  by `Stopping`, and `impl Drop` calls it too; `StreamingScreen::drop` drops `CastSession` (shell
  Esc / `Ctrl+C` / window close path).
- No IO in `draw`, `key`, `hit` or `click`. SSDP, description fetches, SOAP, ffprobe, ffmpeg
  progress and polling all run on worker threads; the screen applies events in one place
  (`apply_event`) and formats all display strings there.

**Transitions:**

| From | Event | To |
|---|---|---|
| open | window starts | `Discovering` (SSDP worker) |
| `Discovering` | reply / scan end with ≥1 TV | stays / `ChooseTv` (cursor = last-used UDN, else first) |
| `Discovering` | scan end with 0 TVs | `NoDevices` |
| `Discovering` / `ChooseTv` | `Enter` on a TV (even mid-scan) | `Source { mode: stored_mode }` |
| `Discovering` / `ChooseTv` / `NoDevices` | `Ctrl+R` or Scan row | `Discovering` (list preserved, new replies append) |
| `NoDevices` | `Enter` | `Discovering` |
| `Source` | `Tab` / chip click | `Source { mode: other }` |
| `Source` | `Enter` valid file/URL (local preflight: exists, regular, readable; URL `is_safe_http_url`) | `Casting { step: Probing }` (URL direct skips probe → `Connecting`) |
| `Casting` | probe done, session ready | `Casting { Serving/Remuxing }` → `Remuxing`/`Transcoding` with progress → `Connecting` |
| `Casting` | `SetAVTransportURI` + `Play` accepted | `Playing` |
| `Casting` | any failure, or TV never fetches the stream within 20 s of `Play` | `Failed { Cast }` (session torn down) |
| `Casting` | `x` cancel / TV-list click | `Stopping { Source }` / `Stopping { ChooseTv }` |
| `Playing` | `x` | `Stopping { Source }` (draft kept) |
| `Playing` | `t` | `Stopping { ChooseTv }` |
| `Playing` | `Pause` / `Play` / `Seek` / volume / mute accepted | `Playing` (optimistic word `Pausing…` until next poll confirms) |
| `Playing` | 3 consecutive poll failures or a rejected control call | `Failed { Cast }` (session torn down, same TV/source kept) |
| `Stopping` | worker reports done | `Source { last mode }` or `ChooseTv` |
| `Failed { Cast }` | `Enter` / Retry | `Casting { Probing }` (same TV + source) |
| `Failed { Cast }` | `s` / `t` | `Source { last mode }` / `ChooseTv` |
| any | window close / `Esc` close / `Ctrl+C` | process exit via shell → Drop → blocking teardown |

Invalid local paths and malformed URLs do **not** leave Source: the field shows an inline error
word (`file not found`, `not a regular file`, `http(s) only`) and the phase is unchanged.

### 4. Wireframes

Each frame is exactly **80** or **152** columns wide. `⋮` stands for the remaining rows of the
24- or 45-row grid, which the card stretches to fill. `<spinner>` is one of the static
`BRAILLE_SPINNER` frames (80 ms tick while a worker is active, 0 Hz idle). Captions name the
state; the last line of each frame is the active legend (key band, or ActionStrip for the pointer
variant in Playing).

**Discovering**

```text
Hayato · Streaming                                                       ⠋ 2 TVs
╭─ TVs ────────────────────────────────────────────────────────────────────────╮
│ ⠋ Searching on 192.168.100.0/24…  SSDP · 3 s left                            │
│                                                                              │
│ ▸ ⏺ Living Room TV   192.168.100.13 · webOS                                  │
│   ⏺ Bedroom TV       192.168.100.24 · webOS                                  │
│                                                                              │
│ ⋮                                                                            │
╰──────────────────────────────────────────────────────────────────────────────╯
^R rescan  ↑↓ select  Enter choose  Esc close                                   
```

```text
Hayato · Streaming                                                                                                                 ⠋ Discovering · 2 TVs
╭─ TVs ──────────────────────────╮ ╭─ Discovering ─────────────────────────────────────────────────────────────────────────────────────────────────────╮
│ ⠋ Searching…                   │ │ ⠋ Asking MediaRenderers on 192.168.100.0/24 (SSDP, 3 s)…                                                          │
│                                │ │                                                                                                                   │
│ ▸ ⏺ Living Room TV             │ │ TVs appear on the left as they answer; Enter on a row picks it immediately.                                       │
│     192.168.100.13 · webOS     │ │ Living Room TV is highlighted first when it answers (last used TV).                                               │
│   ⏺ Bedroom TV                 │ │                                                                                                                   │
│     192.168.100.24 · webOS     │ │ ⋮                                                                                                                 │
│                                │ │                                                                                                                   │
│ ^R rescan                      │ │                                                                                                                   │
╰────────────────────────────────╯ ╰───────────────────────────────────────────────────────────────────────────────────────────────────────────────────╯
^R rescan  ↑↓ select  Enter choose  Esc close                                                                                                           
```

**Choose TV**

```text
Hayato · Streaming                                                         2 TVs
╭─ TVs ────────────────────────────────────────────────────────────────────────╮
│ Pick a TV and press Enter.  2 found                                          │
│                                                                              │
│ ▸ ⏺ Living Room TV   192.168.100.13 · webOS                                  │
│   ⏺ Bedroom TV       192.168.100.24 · webOS                                  │
│                                                                              │
│ Ctrl+R rescans the network.                                                  │
│ ⋮                                                                            │
╰──────────────────────────────────────────────────────────────────────────────╯
↑↓ select  Enter choose  ^R rescan  Esc close                                   
```

```text
Hayato · Streaming                                                                                                                   Choose TV · 2 found
╭─ TVs · 2 found ────────────────╮ ╭─ Choose a TV ─────────────────────────────────────────────────────────────────────────────────────────────────────╮
│ ▸ ⏺ Living Room TV             │ │ No TV selected.                                                                                                   │
│     192.168.100.13 · webOS     │ │                                                                                                                   │
│   ⏺ Bedroom TV                 │ │ Pick a TV on the left with ↑↓ and press Enter.                                                                    │
│     192.168.100.24 · webOS     │ │ Ctrl+R rescans the network; the list keeps the last selected TV.                                                  │
│                                │ │                                                                                                                   │
│ ↑↓ select · Enter choose       │ │ ⋮                                                                                                                 │
│ ^R rescan                      │ │                                                                                                                   │
╰────────────────────────────────╯ ╰───────────────────────────────────────────────────────────────────────────────────────────────────────────────────╯
^R rescan  ↑↓ select  Enter choose  Esc close                                                                                                           
```

**Idle / no TV**

```text
Hayato · Streaming                                                         0 TVs
╭─ TVs ────────────────────────────────────────────────────────────────────────╮
│ ⚠ No TVs answered on 192.168.100.0/24 (SSDP, 3 s).                           │
│                                                                              │
│ Check the TV is on the same Wi-Fi and allows mobile                          │
│ connections (LG webOS: TV On With Mobile).                                   │
│                                                                              │
│ ▸ ↻ Scan again        Enter                                                  │
│ ⋮                                                                            │
╰──────────────────────────────────────────────────────────────────────────────╯
Enter rescan  ^R rescan  Esc close                                              
```

```text
Hayato · Streaming                                                                                                                           No TV found
╭─ TVs · 0 found ────────────────╮ ╭─ No TV found ─────────────────────────────────────────────────────────────────────────────────────────────────────╮
│                                │ │ ⚠ No MediaRenderers answered on 192.168.100.0/24 (SSDP, 3 s).                                                     │
│   No TVs answered.             │ │                                                                                                                   │
│                                │ │ Check that the TV is on the same Wi-Fi and allows mobile connections                                              │
│   Nothing on 192.168.100.0/24  │ │ (LG webOS: Connection → TV On With Mobile / Mobile Connection Management).                                        │
│   answered SSDP in 3 s.        │ │                                                                                                                   │
│                                │ │ ▸ ↻ Scan again   (Enter or Ctrl+R)                                                                                │
│ ^R rescan                      │ │ ⋮                                                                                                                 │
╰────────────────────────────────╯ ╰───────────────────────────────────────────────────────────────────────────────────────────────────────────────────╯
Enter rescan  ^R rescan  Esc close                                                                                                                      
```

**Source — local file**

```text
Hayato · Streaming                                                          File
╭─ Source · Living Room TV ────────────────────────────────────────────────────╮
│ TV    ⏺ Living Room TV · 192.168.100.13                                      │
│                                                                              │
│ [ File ]   URL          Tab switches · click a chip                          │
│                                                                              │
│ Path  /home/brunux/Videos/demo.mkv█                                          │
│       type or paste · Enter casts                                            │
│                                                                              │
│ Recents  1–3 or click                                                        │
│ 1 ▶ demo.mkv            1.4 GB   10:42 today                                 │
│ 2 ▶ holiday-2025.mp4     812 MB  3 days ago                                  │
│ 3 ▶ concert.mkv           2.1 GB last week                                   │
│ ⋮                                                                            │
╰──────────────────────────────────────────────────────────────────────────────╯
Enter cast  Tab URL  1–5 recent  Esc clear/back                                 
```

```text
Hayato · Streaming                                                                                                                         Source · File
╭─ TVs · 2 found ────────────────╮ ╭─ Source · Living Room TV ─────────────────────────────────────────────────────────────────────────────────────────╮
│ ▸ ⏺ Living Room TV             │ │ Mode   [ File ]   URL                 Tab switches · click a chip                                                 │
│     192.168.100.13 · webOS     │ │                                                                                                                   │
│   ⏺ Bedroom TV                 │ │ Path   /home/brunux/Videos/demo.mkv█                                                                              │
│     192.168.100.24 · webOS     │ │        type or paste · Enter casts · Esc clears / backs out                                                       │
│                                │ │                                                                                                                   │
│ ^R rescan                      │ │ Recent files                                                                                                      │
│                                │ │ ▸ ▶ demo.mkv                1.4 GB    10:42 today                                                                 │
│                                │ │   ▶ holiday-2025.mp4         812 MB   3 days ago                                                                  │
│                                │ │   ▶ concert.mkv               2.1 GB   last week                                                                  │
│                                │ │                                                                                                                   │
│                                │ │ ⋮                                                                                                                 │
╰────────────────────────────────╯ ╰───────────────────────────────────────────────────────────────────────────────────────────────────────────────────╯
Enter cast  Tab File/URL  1–5 recent  p proxy  Esc clear/back                                                                                           
```

**Source — URL**

```text
Hayato · Streaming                                                           URL
╭─ Source · Living Room TV ────────────────────────────────────────────────────╮
│ TV    ⏺ Living Room TV · 192.168.100.13                                      │
│                                                                              │
│ File   [ URL ]          Tab switches · click a chip                          │
│                                                                              │
│ URL   https://example.org/clip.mp4█                                          │
│       http(s) only · handed straight to the TV                               │
│                                                                              │
│ ▸ [ ] Play through this laptop (proxy)   p                                   │
│       relay the URL via the local server                                     │
│                                                                              │
│ ⋮                                                                            │
╰──────────────────────────────────────────────────────────────────────────────╯
Enter cast  Tab file  p proxy  Esc clear/back                                   
```

```text
Hayato · Streaming                                                                                                                          Source · URL
╭─ TVs · 2 found ────────────────╮ ╭─ Source · Living Room TV ─────────────────────────────────────────────────────────────────────────────────────────╮
│ ▸ ⏺ Living Room TV             │ │ Mode   File   [ URL ]                 Tab switches · click a chip                                                 │
│     192.168.100.13 · webOS     │ │                                                                                                                   │
│   ⏺ Bedroom TV                 │ │ URL    https://example.org/clip.mp4█                                                                              │
│     192.168.100.24 · webOS     │ │        http(s) only · handed straight to the TV                                                                   │
│                                │ │                                                                                                                   │
│ ^R rescan                      │ │ ▸ [ ] Play through this laptop (proxy)   p                                                                        │
│                                │ │        relay the URL through the local server with Range pass-through                                             │
│                                │ │                                                                                                                   │
│                                │ │ ⋮                                                                                                                 │
╰────────────────────────────────╯ ╰───────────────────────────────────────────────────────────────────────────────────────────────────────────────────╯
Enter cast  Tab File/URL  p proxy  Esc clear/back                                                                                                       
```

**Casting — probing or transcode** (probing shows the same card with `Plan  —` and `⠋ Probing
with ffprobe…` in place of the bar; direct play skips to `Connecting`; URL direct shows
`Plan  Direct URL · TV fetches the link`)

```text
Hayato · Streaming                                                     ⠋ Casting
╭─ Casting ────────────────────────────────────────────────────────────────────╮
│ TV    ⏺ Living Room TV · 192.168.100.13                                      │
│ Src   ▶ demo.mkv · 1.4 GB                                                    │
│                                                                              │
│ Plan  Remux to MPEG-TS (H.264 copy · AAC)                                    │
│                                                                              │
│ ███████████░░░░░░░░░░░░  47%                                                 │
│ 489 MB / 1.4 GB · 18.2 MB/s · ETA 0:38                                       │
│                                                                              │
│ Step  Remuxing (ffmpeg) · TV starts when the stream opens                    │
│ ⋮                                                                            │
╰──────────────────────────────────────────────────────────────────────────────╯
x cancel  Esc cancel & close                                                    
```

```text
Hayato · Streaming                                                                                                            ⠋ Casting · Living Room TV
╭─ TVs · 2 found ────────────────╮ ╭─ Casting · Living Room TV ────────────────────────────────────────────────────────────────────────────────────────╮
│ ▸ ⏺ Living Room TV             │ │ Source  ▶ demo.mkv · /home/brunux/Videos/demo.mkv · 1.4 GB                                                        │
│     192.168.100.13 · webOS     │ │ Probe   ffprobe: matroska · H.264 1080p · AC-3 5.1                                                                │
│   ⏺ Bedroom TV                 │ │ Plan    Remux to MPEG-TS · video copy · AAC 192 kbit/s                                                            │
│     192.168.100.24 · webOS     │ │                                                                                                                   │
│                                │ │ █████████████░░░░░░░░░░     47%   489 MB / 1.4 GB · 18.2 MB/s · ETA 0:38                                          │
│ ^R rescan                      │ │                                                                                                                   │
│                                │ │ Step    Remuxing (ffmpeg) · TV starts when the stream opens                                                       │
│                                │ │                                                                                                                   │
│                                │ │ ⋮                                                                                                                 │
╰────────────────────────────────╯ ╰───────────────────────────────────────────────────────────────────────────────────────────────────────────────────╯
x cancel  Esc cancel & close                                                                                                                            
```

**Playing** (identical box in PAUSED with `⏸ Paused` and `Space play`; `live` replaces the
right-hand clock when the TV reports no duration; during `Stopping` the bar is replaced by
`⠋ Stopping — TV stop · ffmpeg ended · server closed`)

```text
Hayato · Streaming                                                       Playing
╭─ Now playing · Living Room TV ───────────────────────────────────────────────╮
│ TV      ⏺ Living Room TV · 192.168.100.13                                    │
│ Source  ▶ demo.mkv · 1.4 GB · remux                                          │
│                                                                              │
│ ▶ Playing                                                                    │
│ 0:12 ━━━╸───────────────────────── 1:47:03                                   │
│ Volume  61%     Mute off                                                     │
│                                                                              │
│ ⋮                                                                            │
╰──────────────────────────────────────────────────────────────────────────────╯
Space pause  ←→ ±10s  +− vol  m mute  x stop  t tv  Esc close                   
```

```text
Hayato · Streaming                                                                                                              Playing · Living Room TV
╭─ TVs · 2 found ────────────────╮ ╭─ Now playing · Living Room TV ────────────────────────────────────────────────────────────────────────────────────╮
│ ▸ ⏺ Living Room TV  ▶ on       │ │ Source   ▶ demo.mkv · 1.4 GB · remux → MPEG-TS                                                                    │
│     192.168.100.13 · webOS     │ │                                                                                                                   │
│   ⏺ Bedroom TV                 │ │ ▶ Playing                                                                                                         │
│     192.168.100.24 · webOS     │ │ 0:12  ━━━╸───────────────────────────────────────────────────────  1:47:03                                        │
│                                │ │                                                                                                                   │
│ ^R rescan                      │ │ Volume   61%       Mute off       TV: http://192.168.100.13:3000                                                  │
│                                │ │                                                                                                                   │
│                                │ │ ⋮                                                                                                                 │
╰────────────────────────────────╯ ╰───────────────────────────────────────────────────────────────────────────────────────────────────────────────────╯
[ Pause ]  [ Stop ]  [ −10s ]  [ +10s ]  [ Vol − ]  [ Vol + ]  [ Mute ]  [ Source ]  [ TVs ]                                                            
```

**Failed**

```text
Hayato · Streaming                                                        Failed
╭─ Failed ─────────────────────────────────────────────────────────────────────╮
│ ⚠ Cast rejected by the TV (UPnP 714: Illegal MIME type)                      │
│ Source  ▶ demo.mkv · 1.4 GB                                                  │
│ Clean   TV stopped · server closed · no ffmpeg                               │
│                                                                              │
│ ▸ ↻ Retry              Enter                                                 │
│   ↩ Change source      s                                                     │
│   ⏺ Choose another TV  t                                                     │
│ ⋮                                                                            │
╰──────────────────────────────────────────────────────────────────────────────╯
Enter retry  s source  t tv  Esc close                                          
```

```text
Hayato · Streaming                                                                                                               Failed · Living Room TV
╭─ TVs · 2 found ────────────────╮ ╭─ Failed · Living Room TV ─────────────────────────────────────────────────────────────────────────────────────────╮
│ ▸ ⏺ Living Room TV             │ │ ⚠  Cast rejected by the TV (UPnP 714: Illegal MIME type)                                                          │
│     192.168.100.13 · webOS     │ │                                                                                                                   │
│   ⏺ Bedroom TV                 │ │ Source   ▶ demo.mkv · 1.4 GB                                                                                      │
│     192.168.100.24 · webOS     │ │ Clean    TV stop sent · HTTP server closed · no ffmpeg running                                                    │
│                                │ │                                                                                                                   │
│ ^R rescan                      │ │ ▸ ↻ Retry                  Enter re-casts the same TV and source                                                  │
│                                │ │   ↩ Change source          s                                                                                      │
│                                │ │   ⏺ Choose another TV      t                                                                                      │
│                                │ │                                                                                                                   │
│                                │ │ ⋮                                                                                                                 │
╰────────────────────────────────╯ ╰───────────────────────────────────────────────────────────────────────────────────────────────────────────────────╯
Enter retry  s source  t tv list  Esc close                                                                                                             
```

### 5. Keys, pointer and CLI

No `Alt` bindings anywhere. `Ctrl+C` always passes through to the shell (close → teardown);
`Ctrl+Q` quits; `Ctrl+R` refresh/rescan only. Notation `^X` in bars, `Ctrl+X` in prose.

| Context | Keys | Action |
|---|---|---|
| Global | `?` / `F22` | help overlay from `keybar()` (off while input is focused) |
| `Discovering` / `ChooseTv` | `↑`/`↓`, `j`/`k`, `Enter`, `Ctrl+R` | select TV / choose it / rescan |
| `NoDevices` | `Enter`, `Ctrl+R` | rescan |
| `Source` | type, paste (bracketed), `Tab` or click chip | edit field; switch File ↔ URL |
| `Source` (File) | `Enter`, `1`–`5`, click recent | cast typed path; cast recent N |
| `Source` (URL) | `Enter`, `p` or click toggle | cast direct; toggle proxy |
| `Source` | `Esc` | non-empty draft: clear it; empty draft: return to `ChooseTv` |
| `Casting` | `x`; click Cancel pill; `Esc`/`Ctrl+C` | cancel to Source; cancel & close |
| `Playing` | `Space`, `←`/`→`, `+`/`-`, `m`, `x`, `t`, `Ctrl+R` | play/pause, seek ∓10 s, volume ±5, mute toggle, stop → Source, TV list, refresh status now |
| `Playing` | `Esc` / `Ctrl+C` | close window → teardown (stops TV) |
| `Failed` | `Enter`, `s`, `t`, `Esc` | retry / change source / choose TV / close |
| Help open | `?`, `Esc`, `F22` | close overlay |

`Esc` is the shell's close key; the one consumption is clearing/backing out of `Source` while a
draft exists. `F21` maps to `Tab` (mode toggle), `F22` to help; `F23` is unused.

**Pointer/touch:** every clickable row or pill is at least one grid row high (`Design` row stride)
and the mode chips span whole half-rows (≥ 16 columns). Click selects + activates like Enter
(TV row → Source, recent → cast, action row/pill → its key). The progress bar and position gauge
are display-only. `hit` / `click` take `&Design` (inv 5) and recompute from the drawn rects.

**CLI complement** (same engine crate; no daemon — each command is a short SOAP exchange with
3 s read/write deadlines, except `play` which holds the server until interrupted):

| Command | Behaviour |
|---|---|
| `hayato streaming` / `hayato-streaming` | TUI (Shape::Studio, `1140×740`) |
| `streaming discover [--timeout 3] [--json]` | one SSDP scan; prints `name  ip:port  model  udn` rows or JSON |
| `streaming devices [--json]` | saved TVs from `streaming.json` (no network) |
| `streaming status [--tv NAME\|IP] [--json]` | one-line TV state: `Living Room TV · PLAYING · 0:12/1:47:03 · vol 61% · demo.mkv` |
| `streaming play <path\|url> [--tv …] [--mode auto\|direct\|remux\|transcode] [--proxy]` | headless cast in the foreground; `Ctrl+C`/SIGINT tears down (Stop, kill ffmpeg, close listener) |
| `streaming pause\|resume\|stop [--tv …]` | AVTransport `Pause` / `Play` / `Stop` |
| `streaming seek <±N\|h:mm:ss> [--tv …]` | relative (`REL_TIME`) or absolute (`ABS_TIME`) seek |
| `streaming volume <0-100\|+N\|-N> [--tv …]`, `mute <on\|off\|toggle> [--tv …]` | RenderingControl volume/mute |

Optional `--tv` defaults to `last_tv`. Exit codes: 0 ok, 1 failure (message on stderr), 2 usage.
`status`/`pause`/`resume`/`stop`/`seek`/`volume`/`mute` work after the TUI window has closed
because the TV is the transport authority; resuming a *locally served* file after close is not
possible without a daemon — the TUI is the way to restart it (stated in help).

### 6. Engine rules (concise)

- **SSDP:** UDP `239.255.255.250:1900`, `M-SEARCH` with `ST: urn:schemas-upnp-org:device:
  MediaRenderer:1`, `MX: 2`, two sends 1.5 s apart, listen ≤3 s; read `LOCATION`, `USN`, `ST`.
  Worker fetches each `LOCATION` device description over HTTP (connect/read deadline 1.5 s),
  extracts UDN, friendlyName, modelName, `AVTransport` and `RenderingControl` control URLs
  (`quick-xml`, already in `Cargo.lock`), dedupes by UDN, filters `MediaRenderer`. One shared
  HTTP/SOAP client: `std::net::TcpStream` with deadlines, HTTP/1.1 `Connection: close`,
  `SOAPACTION: "urn:schemas-upnp-org:service:AVTransport:1#<Action>"`; no new HTTP dependency.
- **HTTP server:** bind the detected LAN address (`detect_lan_ip` / `bind_lan_listener` rules,
  inv 10b) on port 0, URL `http://<lan-ip>:<port>/s/<token>/<name>`. `token` is 128 bits from
  `/dev/urandom`, per session, never persisted. Only `GET`/`HEAD`; wrong/absent token → 404;
  never serves a path from the request (token maps to one session source). At most 2 concurrent
  connections, 10 s header deadline (`HEADER_DEADLINE`), short socket write timeouts. File mode:
  `Accept-Ranges: bytes`, single range → 206 with `Content-Range`, bad range → 416. Transcode
  mode: one client, ffmpeg stdout streamed with connection-close framing (no Content-Length);
  a seek request in transcode mode is ignored with 200 (P1: restart ffmpeg at `-ss`). URL proxy:
  local server fetches the remote URL (blocking reqwest already in `Cargo.lock`, HTTPS OK) and
  relays bytes, forwarding `Range`.
- **Probe:** local files always run `ffprobe -v error -print_format json -show_format
  -show_streams <path>` (no shell; path is one argv). Missing `ffprobe` → `Failed { Cast }` with
  `ffprobe not found — install ffmpeg`, Retry re-runs. Decision: supported container + H.264/HEVC
  video + AAC/AC3/MP3 audio → **direct**; video copy + container/audio change → **remux**
  (`-c:v copy -c:a aac -b:a 192k -f mpegts`); otherwise **transcode** (`-c:v libx264 -preset
  veryfast -crf 21 -maxrate 12M -bufsize 24M -c:a aac -b:a 192k -ac 2 -f mpegts`). Unsure → remux
  (conservative, cheaper than transcode). ffmpeg argv has no credentials; stdout piped, stderr
  discarded to a bounded tail for error text; `-progress pipe:1` gives `out_time_us` parsed into
  percent/ETA against the probed duration (indeterminate `⠋` when duration is unknown). ffmpeg is
  spawned lazily on the TV's first `GET`, so progress in `Casting` reflects real work; child is
  owned by `CastSession` and killed on teardown (SIGTERM, wait 500 ms, SIGKILL).
- **AVTransport flow:** `SetAVTransportURI` (CurrentURI = local URL or the user URL; CurrentURI
  MetaData = minimal DIDL-Lite `object.item.videoItem` with title = filename/basename) then
  `Play Speed=1`; accepted response → `Playing`. `Stop` best effort on teardown (500 ms deadline).
  Poll loop while `Playing`: every 1 s `GetTransportInfo` + `GetPositionInfo`; volume/mute on
  entering Playing and after each change (`RenderingControl`). 3 consecutive failures → `Failed`.
- **Teardown (single path, idempotent):** mark closed → AVTransport `Stop` if a cast had been
  started and the TV is reachable (≤500 ms, skipped on `Failed` already torn down) → close relay
  upstream → kill/reap ffmpeg → drop listener and join accept thread (accept loop uses a 100 ms
  poll or self-connect wake) → join poll thread → `cast = None`. Total bounded ≤1.5 s on close;
  `Stopping` in the TUI keeps the window responsive while the worker does it. `Drop` of
  `StreamingScreen` runs the blocking variant; `hayato-streaming play` installs a SIGINT/SIGTERM
  hook that runs the same teardown.
- **Persistence:** `$XDG_STATE_HOME/hayato/streaming.json` via
  `hayato_theme::store::write_atomic` (temp + fsync + rename), every field `#[serde(default)]`,
  `0600` not required (no secrets, no active session token): `tvs` (UDN, name, ip, model,
  last_seen; cap 8), `recents` (path, played_at; cap 10, missing files marked `(missing)` on load
  and rejected on Enter), `last_tv: Option<String>`, `source_mode`, `proxy`. Written on TV choose,
  cast start, and clean teardown — never per frame.

### 7. Widget and theme reuse map

| Need | Reuse from `hayato-ui` |
|---|---|
| Header band | `Header` (`Hayato · Streaming`), `Header` status line |
| Cards, body frame | `draw_card` / `draw_card_with`, `Density` (`row_stride`, `header_height`) |
| TV rail, recents | `ListState` (`Row`, `Tier`, `update_rows` by `.value` = UDN / path so async arrival keeps selection), `draw_scrollbar` (automatic) |
| TV icon, file/URL, actions | `Glyph::{Display, Video, Link, Globe, Play, Pause, Stop, Volume, Clock, Warning, Check, Sync, Search}` |
| Source field | `Input` / `render_field` (cursor, paste, editing; always focused in Source) |
| Mode chips, recent shortcuts | `Row` hit rects via `Screen::hit` / `click` (no separate widget) |
| Spinner | static `BRAILLE_SPINNER` table, 80 ms tick while working, 0 Hz idle |
| Transcode progress, position | `draw_gauge` / `draw_gauge_with` / `draw_progress`, `put_percent` |
| Direct / Remux / Transcode badges | `draw_badge` (word + colour, never colour alone) |
| Keyboard legend | `KeyHint`, `keybar()`, `draw_keybar` |
| Pointer/touch legend | `ActionStrip`, `ActionItem`, `ActionStripEvent` (Playing: Pause/Play, Stop, −10s, +10s, Vol −, Vol +, Mute, Source, TVs; Cancel in Casting) |
| Background one-shots (SSDP scan, ffprobe) | `ActionRunner<T>` + in-window status line (no toasts) |
| Empty / failure bodies | `centered` + `draw_empty` / `draw_failure` styling |
| Text drawing | `put`, `put_trunc`, `TextStyle` |
| Window split | `system::split_panes` at `DUAL_PANE_MIN_WIDTH = 84` |
| Colours | `ColorRole` only via `Design` |

`TaskView` is deliberately **not** used: it is a blocking step/log modal, while casting is live,
cancellable and keeps the TV rail. `ActionRunner` covers discovery and one-shot probes; the
long-lived cast session is a small explicit `CastSession` worker because it needs bidirectional
events and deterministic `Drop` teardown.

**Colour roles:** `Accent` = focus, mode chip selection, spinner, progress fill; `Ok` = Playing /
connected; `Warn` = probing, pausing, transcoding, stopping (in progress words); `Danger` =
`Failed` icon + error line; `Muted` = hints, meta, secondary values; `Border` = card edges;
`Selection` / `SelectionText` / `SelectionDim` = selected TV or recent row (accent bar + bold
label are the non-colour cue); `KeyText`/`Accent` for key chips; `Dim` only decoration. Every
status shows a word or number beside glyph and colour (`Playing`, `Paused`, `Stopping…`, `47%`,
`Muted`). Theme contrast floors in `hayato-theme` give ≥4.5:1 for text/muted, 3:1 for borders;
no raw colours, no hard-coded RGB. All truncation is `put_trunc` by display width
(`unicode-width`) so paths keep their basename visible and CJK/emoji names never split.

**Zero-allocation steady state (inv 3):** every mutable display string (TV name/ip line, source
label, position clock `m:ss / h:mm:ss`, percent, ETA, rate, error text, spinner frame, status
word) lives in pre-allocated buffers in `StreamingScreen` and is rewritten only in
`apply_event`/state change (worker event ingest, ≤1 Hz in Playing) using `clear()` + `push_str`
(no new allocation after first fill). `draw` only reads `&str` and static tables; `ListState`
rows are rebuilt only when the device/recent set changes; static `&str` arrays hold all badges and
status words; the spinner advances by slicing a static frame table into a fixed buffer — not
`format!` per tick. Witness: `crates/hayato-streaming/tests/no_alloc.rs` mirrors
`hayato-ui/tests/no_alloc.rs` with a counting global allocator and asserts zero allocations over
120 consecutive steady-state frames at 80×24 and 152×45; the spinner tick counts as a state
change and is excluded from the steady window.

### 8. Priority ranking

**P0 (this spec ships when these work on the LG TV):**
1. SSDP discovery on open (async, spinner, dedupe, persisted last-TV preselection), `Ctrl+R`
   rescan, `Discovering`/`ChooseTv`/`NoDevices` states and error handling.
2. Source form: File (typed/pasted + recents `1`–`5`/click) and URL (direct; proxy toggle),
   validation without leaving Source; persisted recents.
3. Casting: ephemeral LAN HTTP server with Range, ffprobe-gated direct/remux/transcode, progress,
   `x` cancel, 20 s no-fetch timeout.
4. Playing: polled state + position + volume/mute, play/pause/stop/seek ±10 s/volume ±5/mute,
   `x`/`t` navigation, failure → Failed with retry.
5. Clean teardown everywhere (Stop, kill ffmpeg, close listener, join threads; Drop + SIGINT in
   `play`), verified by tests and `ss`/`pgrep` on hardware.
6. CLI: `discover`, `devices`, `status`, `play`, `pause`, `resume`, `stop`, `seek`, `volume`,
   `mute` with `--tv` and `--json` where listed.

**P1:** manual TV address entry (`Type TV address…`) for blocked multicast; transcode seek by
restarting ffmpeg with `-ss`; file picker (`^O`) alongside typing; embedded ffprobe title in DIDL;
automatic reconnect/poll-recovery without re-entering Source; proxy/resume niceties.

**P2:** subtitle sidecar via DIDL `CaptionInfo`; queue/multi-file casting; GENA eventing; cast to
multiple TVs; hardware encoder profiles; content-directory browsing on the TV.

### 9. Integration and witnesses

- **New crate** `desktop/rust/crates/hayato-streaming` (workspace member):
  `src/lib.rs` (args, `run(terminal, design, args)`), `src/main.rs` (thin binary
  `hayato-streaming`), `src/phase.rs`, `src/screen.rs` (`StreamingScreen: Screen`, `phase()`,
  `keybar()`, `allows_help_key()`, `desired_size()`), `src/ssdp.rs`, `src/upnp.rs`,
  `src/server.rs`, `src/probe.rs`, `src/cast.rs` (`CastSession`, worker, `teardown`), `src/store.rs`,
  `src/cli.rs`. Dependencies: `hayato-ui`, `hayato-theme`, `ratatui`, `serde`, `serde_json`,
  `quick-xml`, `unicode-width`, `reqwest` (blocking, for URL relay; already in `Cargo.lock`),
  `libc` (signals), plus existing workspace path deps only.
- **`hayato-cli`**: `Cargo.toml` path dep; `command.rs` adds `CommandSpec { path: "streaming",
  summary: "cast a file or URL to a TV (DLNA/UPnP)", shape: Shape::Studio, symlinks:
  &["hayato-streaming"], installed: &["hayato-streaming"] }`; `lib.rs::execute` matches
  `"streaming"` → `hayato_streaming::run(terminal, design, &resolved.args)`; `tools.rs` adds the
  `Streaming` tool name/keywords; `menu/table.rs` adds one `PALETTE_EXTRA` row (All tools) with
  `Glyph::Display`, category `Play`, action `Program::System("hayato")` args `["streaming"]`.
  No 21st `ROOT` row (inv 18).
- **Manual:** new `desktop/uis/sway/files/usr/share/doc/hayato/13-streaming.md` (how to open,
  discover, cast file/URL, controls, CLI, what to do when no TV appears, how to stop/undo:
  `x` / `hayato streaming stop` / closing the window stops the TV and closes the server);
  `02-menus.md` All tools row; cross-link from `12-share.md`.
- **`desktop/AGENTS.md`:** one bullet: DLNA casting lives in its own crate, is daemonless, the TV
  is transport authority, the LAN HTTP server follows inv 10b and is torn down by the single
  teardown path on every exit.

## Implementation notes

Reconciles §6/§9 with what landed in `desktop/rust/crates/hayato-streaming`:

- **Dependencies:** no `quick-xml` and no `reqwest`. Device/SOAP XML is parsed and built
  with a small std-only module (`src/xml.rs`); HTTP/1.1 with deadlines lives in `src/http.rs`
  (`std::net::TcpStream`, `Connection: close`). The crate depends on `hayato-ui`,
  `hayato-theme`, `ratatui`, `serde`, `serde_json`, `unicode-width` and `libc`.
- **Modules:** `ssdp.rs`, `upnp.rs`, `http.rs`, `xml.rs`, `media.rs` (replaces the planned
  `probe.rs`: probing, mode decision, ffmpeg argv, `-progress` parsing, ETA), `server.rs`,
  `session.rs` (`CastSession` push/stop/teardown, shared by `cast.rs`'s worker and the CLI
  subcommands), `cast.rs` (worker events, polling, 20 s no-fetch watchdog), `store.rs`,
  `screen.rs` (the single `Phase` enum and screen), `cli.rs`, `lib.rs`, `main.rs`.
- **HTTP server:** `MAX_CONCURRENT_CONNS = 8` (not 2), slot guard, 10 s header deadline,
  `GET`/`HEAD` only, 128-bit `/dev/urandom` token with constant-time compare, wrong token →
  404, Range/206/416 for local files, no path taken from the request.
- **Progress:** ffmpeg stdout carries the MPEG-TS stream, so `-progress pipe:2` is parsed by
  a stderr reader thread (`FfmpegProgress` + `parse_progress_line`), exposed via
  `MediaServer::progress()` and surfaced as `CastEvent::Progress { fraction, speed, eta_secs }`.
  The screen shows the gauge percent for remux/transcode when a fraction exists and an
  indeterminate spinner otherwise (no duration).
- **Remux/transcode argv:** Remux `-c:v copy -c:a aac -b:a 192k`; Transcode
  `-c:v libx264 -preset veryfast -crf 21 -maxrate 12M -bufsize 24M -pix_fmt yuv420p
  -c:a aac -b:a 192k -ac 2`; both end `-f mpegts pipe:1`. Direct-play containers are
  `mp4 m4v mov mkv webm ts m2ts mts` with supported video/audio codec sets in `media.rs`.
  Without `ffprobe`, a direct-container file falls back to direct, anything else to transcode.
- **URL proxy:** ffmpeg itself fetches the URL (`-i <url> -c copy -f mpegts pipe:1`) and
  streams MPEG-TS to the TV, rather than relaying bytes with Range forwarding; HTTPS is
  whatever ffmpeg supports. Direct URL casts still push the URL itself to the TV.
- **Discovery tests:** no `HAYATO_STREAMING_SSDP_ADDR` override was added. SSDP parsing and
  the LG description fixture are unit-tested; `ssdp::describe`/`http` are exercised against
  loopback TCP in unit tests; the real LAN path was checked read-only with
  `hayato streaming discover --json` / `status --json` against the LG TV.
- **Integration tests:** `tests/mock_tv.rs` (loopback TV: push, state, pause/seek/volume/mute,
  single `Stop`, port refused after stop), `tests/fake_media.rs` (fake `ffprobe`/`ffmpeg`:
  remux path, progress fields/fraction/ETA, TV fetch, child reaped, server closed),
  `tests/no_alloc.rs` (playing frame allocation), `tests/screen_keys.rs` (keys, inline
  errors, help gating), `tests/snapshots.rs` (18 fixture states × 80×24/152×45). The extra
  real-ffmpeg 2 s smoke test was not added.

## Acceptance criteria

- [ ] behaviour: opening `hayato streaming` shows a spinner in `Discovering`; TVs appear as SSDP
      replies arrive; `Enter` on `Living Room TV` (the LG at `192.168.100.13`, preselected when
      last used) moves to `Source`.
- [ ] behaviour: in `Source`, typing/pasting a path or choosing a recent file casts it; `Tab`
      switches to URL, `p` toggles proxy; casting an MP4 direct, an MKV H.264 by remux and an
      incompatible file by transcode each reach `Playing` and show progress/cancel in `Casting`.
- [ ] behaviour: in `Playing`, `Space`, `←`/`→`, `+`/`-`, `m`, `x`, `t` change the TV state and
      the displayed word/position/volume follow within 1 s.
- [ ] failure: no TV found → `NoDevices` with the network hint and Scan again; missing ffprobe →
      `Failed` naming `ffprobe not found — install ffmpeg`; SOAP rejection → `Failed` with fault
      code and `Clean  TV stop sent · server closed · no ffmpeg`; missing file/bad URL → inline
      error, phase stays `Source`; nothing panics or leaves the window blocked.
- [ ] teardown: closing the window / `x` / `t` / `Esc` / `Ctrl+C` during a cast sends AVTransport
      `Stop` when the TV is reachable, kills ffmpeg, closes the listener; afterwards `ss -ltnup`
      shows no listener and `pgrep -f ffmpeg` is empty.
- [x] compatibility: `hayato streaming`, `hayato-streaming` and the All tools row all open the
      same Studio window; `hayato --help` lists `streaming`; every CLI subcommand in §5 exits with
      documented codes and `--json` is valid JSON.
- [x] witness: `desktop/scripts/check-desktop.sh` fails if the crate is not in the workspace, the
      binary is not installed, `command.rs`/`menu/table.rs` loses the row, any Phase snapshot at
      80×24 or 152×45 is missing, or `hayato-cli/tests/keys.rs` rejects a hint; `cargo test` in
      `hayato-streaming` includes the no-alloc witness.
- [x] witness: `13-streaming.md` explains use and undo; `02-menus.md` lists the tool.
- [x] witness: `desktop/AGENTS.md` carries the streaming bullet.
- [x] unit/integration tests in §Tests pass (`cargo test --manifest-path desktop/rust/Cargo.toml`).

## Tests

- **Unit (`cargo test`):**
  - `ssdp::tests`: M-SEARCH builder; response header parser (`LOCATION`/`USN`/`ST`, case-insensitive
    keys, CRLF); dedupe by UDN; scan deadline with zero replies → `NoDevices` event.
  - `upnp::tests`: device-description XML fixture (LG MediaRenderer) → UDN/name/model and both
    control URLs; service-type pick (ignore ConnectionManager for transport); SOAP envelope
    builder for every action; SOAP response parser including fault (`714 Illegal MIME type`, `500`)
    → `StreamError::Fault`; DIDL-Lite metadata escaping (`&`, `<`, quotes in filenames);
    deadline timeout → retryable error.
  - `probe::tests`: ffprobe JSON fixtures (MP4 H.264+AAC → direct; MKV H.264+AC3 → remux;
    HEVC/VP9/odd audio → transcode; unknown → remux); ffmpeg argv tables; `-progress` parser
    (`out_time_us`, `speed`, ETA math, indeterminate duration).
  - `server::tests`: range parser (`bytes=0-`, `bytes=100-199`, `bytes=-500`, invalid → 416),
    206/416 headers, token check → 404, method/HEAD, path token map, URL relay Range forwarding.
  - `store::tests`: JSON round-trip, missing fields default, recents cap, atomic write path,
    missing recent file flagged `(missing)`.
  - `phase::tests`: transition table from §3 (every allowed edge, every rejected event leaves
    state unchanged), `Phase::name()` strings, teardown idempotence (Stop sent once, children
    killed, listener closed), Drop runs teardown on every exit path.
  - `screen::tests`: `keybar()` hints parse (`keys.rs`), `allows_help_key()` false only while
    Source input focused, digits cast recents, Esc clears then backs out, clipping at 80 cols.
- **Snapshot (`TestBackend`, text assertions like `hayato-cli/tests/screens.rs`):** one per visual
  state at 80×24 **and** 152×45: `Discovering` (0/2 TVs), `ChooseTv`, `NoDevices`, `Source` File
  (with recents, one missing), `Source` URL (proxy off/on), `Casting` Probing, `Casting` Remux
  47%, `Casting` Transcode indeterminate, `Playing` playing, `Playing` paused, `Playing` live
  (unknown duration), `Stopping`, `Failed` discover, `Failed` cast fault, plus pointer-legend
  variant of `Playing` (ActionStrip) and `?` help overlay. Snapshots are asserted through
  `hayato-cli/tests/screens.rs` (or a `hayato-streaming/tests/screens.rs` registered in
  `check-desktop.sh`).
- **Integration (temp dir, loopback, no real TV):**
  - Mock TV: local TCP HTTP server on `127.0.0.1:0` implements GetTransportInfo /
    GetPositionInfo / GetVolume / SetVolume / SetMute / Pause / Play / Stop, records received SOAP
    bodies, and on `SetAVTransportURI` fetches the given URL with `Range: bytes=0-1023`; assert
    206 and the first 1024 bytes; assert `Play` follows; teardown sends `Stop` and the session's
    port refuses connections afterwards.
  - Fake `ffprobe`/`ffmpeg` shell scripts first in `PATH` (no system ffmpeg dependency): probe
    emits the MKV fixture, ffmpeg emits `-progress` lines and MPEG-TS-looking bytes; assert
    progress events, % buffer, and that teardown kills and reaps the child (no zombie; `kill -0`
    fails). If real `ffmpeg`/`ffprobe` exist, one extra smoke test on a generated 2 s clip.
  - `hayato-streaming discover --json` against a loopback SSDP test hook (port injected through
    env `HAYATO_STREAMING_SSDP_ADDR` only in debug/test builds) returns the mock TV JSON;
    `store` isolation via `XDG_STATE_HOME` temp dir.
- **Hardware (goes to `reports/028-streaming-lg-webos.md`):** on the Hayato + LG webOS TV
  (`192.168.100.13`): `hayato streaming discover` finds it; cast MP4 (direct), MKV H.264 (remux),
  HEVC/MKV (transcode) with progress; URL direct; URL proxy; play/pause, seek, volume, mute;
  close window mid-remux and confirm the TV shows stopped, `ss -ltnup` has no listener and
  `pgrep -f ffmpeg` is empty; `hayato streaming stop` after close works.

## Risks

- **Most likely silent failure: a leaked listener or ffmpeg child on close/cancel, or a TV left
  playing.** Caught by the teardown unit/idempotence tests, the mock-TV integration assertion that
  the port is refused and the child reaped after `teardown()`, the no-alloc snapshot harness
  holding no sockets, and the hardware checklist (`ss`, `pgrep`).
- **Per-frame allocation sneaking into the 1 Hz position refresh or spinner.** Caught by the
  counting-allocator test covering 120 steady frames plus a spinner-tick frame; all formatting
  stays in `apply_event`.
- **SSDP false negatives (multicast blocked, TV asleep / "TV On With Mobile" off, wrong subnet).**
  Caught by the explicit `NoDevices` state with hint and rescan; P1 manual address entry. Not a
  silent empty list.
- **TV refuses the container/MIME (UPnP 714/716) despite the compatibility table.** Conservative
  rule: when unsure choose remux, and `Failed { Cast }` shows the fault code with Retry/Change
  source; hardware checklist covers all three modes.
- **Transcode progress/seek mismatch (TV issues Range during live MPEG-TS).** v1 answers 200 and
  ignores the range with a worded "seek unavailable" in Playing when transcode mode is active;
  hardware test confirms playback starts; P1 restarts ffmpeg at `-ss`.
- **Blocking Drop on close (≤1.5 s Stop deadline + kill wait) could feel like a hang if the TV is
  offline.** Teardown is bounded by 500 ms Stop + 500 ms child wait + 500 ms SIGKILL; `Failed`
  paths are already torn down and skip the Stop.

## Open questions

1. Does the LG webOS TV accept bare `.mkv` over HTTP (`video/x-matroska`) so the common case can
   be direct instead of remux? Hardware run decides whether the compat table starts with MKV
   direct or always remux.
2. TV URL proxy: is `reqwest` acceptable for HTTPS relay in the new crate (it is already in
   `Cargo.lock`), or should the proxy stay plain-HTTP only in v1?
   **Resolved:** neither — the proxy delegates fetch/remux to ffmpeg (`-i <url> -c copy -f
   mpegts pipe:1`), so the crate needs no HTTP client dependency and inherits ffmpeg's TLS.
3. Should `hayato streaming status` fall back to reading `streaming.json` when the TV is asleep
   (showing `last seen: …`, exit 0) or always exit 1 when the TV cannot be reached?

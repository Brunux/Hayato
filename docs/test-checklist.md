# Hardware Test Checklist (`0.8.0`)

Manual verification checklist for a booted Hayato image covering everything a script cannot judge with eyes, ears, or touch.

Run automated checks first (`check-system.sh`), then walk through the relevant sections below and record both results in `reports/`. See [README.md](README.md) for flashing instructions and [CONTRIBUTING.md](CONTRIBUTING.md) for developer checks.

## At a Glance

| Phase | Command / Entry | Pass Criteria |
|---|---|---|
| **Version match** | `cat /etc/debian-aarch64-revision ~/Dev/Hayato/REVISION ~/Dev/Hayato/VERSION` | Same commit, device, UI, kernel, and version (`0.8.0`) |
| **Automated checks** | `/usr/local/sbin/check-system.sh ~/Dev/Hayato` | `0 FAIL` (`WARN`/`SKIP` lines explained in `reports/`) |
| **Targeted desktop module** | `desktop/scripts/check-desktop.sh --only <domain>` | `0 FAIL` for changed area |
| **Interactive E2E** | `desktop/scripts/e2e-desktop.py --workspace 9` | Wayland input, window geometry, and `hayato mcp` calls pass |

## Before Anything Else

```sh
cat /etc/debian-aarch64-revision ~/Dev/Hayato/REVISION ~/Dev/Hayato/VERSION
/usr/local/sbin/check-system.sh ~/Dev/Hayato
```

- The revision in `/etc/debian-aarch64-revision` must match the build you intend to test.
- `/etc/os-release` (`VERSION_ID`) and `/etc/issue` must match `VERSION` (`0.8.0`).
- `check-system.sh` dispatches `/usr/libexec/hayato/check/10-core.sh`, `20-device.sh`, and `30-desktop.sh` and must end with **`0 FAIL`**.

> [!NOTE]
> `check-system.sh` is installed at `/usr/libexec/hayato/check-system.sh` with symlinks at `/usr/sbin/check-system.sh` and `/usr/local/sbin/check-system.sh`. When invoked as root with an active Wayland session, it re-execs as the session user so desktop checks inspect the real `$HOME` and `XDG_RUNTIME_DIR`.

## Trying Changes on a Live System Without Rebuilding

When testing overlay or binary changes directly on hardware before cutting a new image:

| Step | Expected |
|---|---|
| `sudo cp -a <checkout>/desktop/uis/sway/files/. /` | `/`, `/etc`, and `/usr` remain `755 root:root` (`stat -c '%a %U:%G'`). Never run `rsync -a <tree>/ /` directly, which overwrites destination root ownership/modes. |
| `sudo -n true && stat -c '%a' /usr/bin/sudo` | Succeeds and prints `4755`. Never run recursive `chown` over `/etc` or `/usr` (strips setuid bits). |
| Rebuild/install `hayato` (`[profile.quick]` for fast local testing) | `hayato --version` responds cleanly with the updated binary. |
| Reboot and check `ls -ld /run/lock && pactl list cards short` | `/run/lock` exists and audio shows a real sink, not only *Dummy Output*. |
| Preserve personal edits before copying | Diff `home/` against `$HOME` so personal overrides (such as `~/.bashrc` or `~/.config/waybar/config.jsonc`) are preserved. |

## Core Desktop, Menus & Launcher

Check the `hayato` multi-call session surfaces (`Alt` is `$mod`; Chromebook **Search** is `Super_L`). Full reference: `/usr/share/doc/hayato/02-menus.md` and `/usr/share/doc/hayato/03-shortcuts.md`.

| Step | Expected |
|---|---|
| `Alt+Space` (or tap **Search**) | Root menu opens in `foot` with aligned Nerd Font glyphs; typing filters immediately. |
| `Alt+D` | Application launcher (`hayato menu apps`) lists `.desktop` entries; typing `chrom` and pressing Enter starts Chromium. |
| `Alt+Shift+D` | Command palette (`hayato menu run`) lists `$PATH` executables; `Shift+Enter` runs the choice in `foot`. |
| `Alt+Tab` | Window switcher (`hayato menu window`) lists open windows over wlroots foreign-toplevel protocol. |
| `Alt+Return` | Opens a terminal via `footclient -N -a foot` (`foot --server`); closing with `Alt+Q` does not respawn a fallback terminal. |
| `Alt+Shift+Return` | Opens the configured default browser (`hayato-browser`). |
| `Alt+/` / `Alt+?` | Opens searchable keybindings (`hayato-keys`) / bundled user manual (`hayato-learn`, chapters `01`–`13`). |
| `Alt+O` | Opens Settings control center (`hayato-settings`). |
| `Alt+C` | Opens Calculator (`hayato-calc`); typing evaluates live and Enter copies the result. |
| `Alt+Minus` / `Alt+Shift+Minus` | Moves focused window to scratchpad / toggles scratchpad visibility. |
| `Alt+Shift+C` | Reloads Sway configuration without errors or duplicate daemons (`pgrep -c -x workstyle` is `1`). |
| `hayato menu --rows` | Prints tab-separated menu rows without opening a window. |
| `HAYATO_UI=1 hayato menu files` inside a framework window | Refuses to nest a second framework window. |

## Themes, Brand & First Boot

| Step | Expected |
|---|---|
| `Alt+Shift+T` | Opens interactive theme picker (`hayato-theme-picker`) with live preview over all 17 built-in themes. |
| `Alt+Ctrl+Shift+T` | Cycles to the next theme (`hayato theme next`), updating Waybar, SwayFX borders, notifications, and wallpaper. |
| `Alt+Shift+W` | Cycles to the next wallpaper of the active theme (`hayato theme wallpaper next`). |
| Desktop wallpaper & lock screen | Brand wallpaper on desktop; lock screen (`Alt+Ctrl+L`) displays lock surface cleanly. |
| `/etc/os-release` & `hostname` | `ID=hayato`, `VERSION_ID` matches `VERSION` (`0.8.0`), hostname matches configured host. |
| Log out to greeter / switch to VT (`Ctrl+Alt+F2`) | Hayato branding appears on both greeter and console banner. |
| First boot on a fresh home | Welcome card appears once per `/etc/machine-id` and does not reappear on subsequent logins. |
| `ls -l /usr/share/icons/Hayato/icon-theme.cache /var/cache/fontconfig` | Icon theme cache and fontconfig cache are populated (no slow first launch). |

## Files, Filer & Search

Full reference: `/usr/share/doc/hayato/10-files.md`.

| Step | Expected |
|---|---|
| `Alt+Ctrl+F` | Opens Files hub (`hayato-files`) with Nerd Font icons and thumbnails in `~/Pictures`. |
| `Alt+Ctrl+G` | Opens Files · Find (`hayato menu files --tab find`); **`Ctrl+3`** switches to Contents (`rg`). |
| `Alt+Shift+F` | Opens GTK4 **Filer** (`hayato-filer "$HOME"`) using the active theme and icons. |
| Tab navigation inside Files hub | `Ctrl+1..5`, `Ctrl+Tab` / `Ctrl+Shift+Tab`, or `Ctrl+PgDn` / `Ctrl+PgUp` switches tabs smoothly. |
| Open images, videos, PDFs, text files | Images open in `imv`, videos in `mpv`, PDFs in `papers` (dark themed via `~/.config/gtk-4.0/`), text files in `bat`. |
| Insert a USB stick | Auto-mounts under `/run/media/$USER/<label>` with user `uid` (via `plugdev` + `udisks2` D-Bus activation); internal eMMC and boot card are never auto-mounted. |

## Capture, Clipboard, Emoji, Translate & Notes

Full reference: `/usr/share/doc/hayato/11-capture.md`.

| Step | Expected |
|---|---|
| `Alt+Ctrl+C` | Opens Capture hub (`hayato-capture`): Shot (`Ctrl+1`), Record (`Ctrl+2`), Camera (`Ctrl+3`), Scan (`Ctrl+4`), Colour (`Ctrl+5`). |
| `Alt+Shift+S` | Area screenshot saves under `~/Pictures/Screenshots/<date>/` and raises a notification. |
| `Alt+I` | Opens Capture · Scan (`hayato capture --tab scan`) for OCR, QR decode, or translation. |
| `Alt+Ctrl+R` | Opens Capture · Record (`hayato capture --tab record`) for screen or webcam recording. |
| `Alt+Ctrl+V` | Opens clipboard history (`hayato-clip`); Enter copies back, `Ctrl+S` shares via Hayato Share. Verify watcher: `pgrep -fx 'wl-paste --watch cliphist store'`. |
| `Alt+Ctrl+E` | Opens emoji picker (`hayato-emoji`); colour emoji render without tofu boxes (`fonts-noto-color-emoji`). |
| `Alt+Ctrl+T` | Translates selected text or clipboard into the language configured in Settings (`~/.config/hayato/translate.conf`). |
| `Alt+Shift+N` | Opens quick Markdown notes (`hayato-notes`). |
| `Alt+Ctrl+N` | Opens notification history and Do Not Disturb controls (`hayato-notify-history`). |
| `Alt+,` / `Alt+Shift+,` / `Alt+Ctrl+,` | Acts on newest notification / dismisses newest / dismisses all visible notifications. |

## Share, Phone Connect, VPN & Streaming

Full reference: `/usr/share/doc/hayato/12-share.md` and `/usr/share/doc/hayato/13-streaming.md`.

| Step | Expected |
|---|---|
| `Alt+Ctrl+U` | Opens Share hub (`hayato share`): Send (`--tab send`), Receive (`--tab receive`), Phone (`--tab phone` / `hayato connect`), QR (`--tab qr`). |
| `Alt+Shift+V` | Opens VPN client (`hayato menu vpn`) for WireGuard & OpenVPN profiles. |
| `hayato streaming` (or `hayato-streaming`) | Opens DLNA/UPnP TV streaming Studio; `hayato streaming discover` finds LG webOS TVs on the LAN. |
| `hayato share --tab qr` | Renders scannable QR code cleanly in `foot`. |

## Agents, Local Console & MCP

Full reference: `/usr/share/doc/hayato/07-agents.md`.

| Step | Expected |
|---|---|
| `` Alt+` `` | Toggles Quake drop-down agent console (`hayato-quake`) floating below Waybar; keeps session alive in scratchpad between toggles. |
| `Alt+Shift+A` | Opens Agents hub (`hayato-agents`) with Coding, Console, and Local model tabs. |
| `Alt+Ctrl+X` (hold & release) | Push-to-talk dictation (`dictate --press` / `dictate --release`). |
| `hayato mcp --tools` | Prints tool manifest and version cleanly. |
| `desktop/scripts/check-desktop.sh --only mcp` | Passes MCP protocol/tool checks with `0 FAIL`. |
| Reload Sway (`Alt+Shift+C`) and call an MCP tool | Compositor socket resolves per call; no stale server processes left after logout. |

## Music, Games & Steam

Full reference: `/usr/share/doc/hayato/09-music.md` and `/usr/share/doc/hayato/08-games.md`.

| Step | Expected |
|---|---|
| `Alt+M` | Toggles **Hayato Cassette** (`hayato-cassette --toggle`) in centered floating scratchpad. |
| Hardware media keys (`XF86AudioPlay`, `Pause`, `Next`, `Prev`) | Control playback via `playerctl`, even while locked. |
| Games library | Lists RetroArch ROMs (`~/Games`) and 9 built-in HTML games (`Breakout`, `Pong`, `Freeway`, `Asterix`, `Seaquest`, `Pac-Man`, `Frozen Bubble`, `Snake`, `/dev/zero`). |
| Gamepad navigation | Controller navigates library menus and plays RetroArch / HTML games; window inhibits idle while fullscreen. |
| `hayato-steam` | Opens Steam Downloader UI cleanly (QR sign-in / PICS depot lookup). |

## Audio, Volume, Brightness & Panels

| Step | Expected |
|---|---|
| `Alt+Ctrl+A` / `Alt+Ctrl+B` / `Alt+Ctrl+W` | Opens Audio (`bar-audio`), Bluetooth (`bar-bt`), and Wi-Fi (`bar-net`) panels. |
| Volume up/down/mute keys | Changes level by 5%, displays OSD progress card over fullscreen windows, works while locked (`--locked`). |
| `Alt+Shift+M` (or `XF86AudioMicMute`) | Toggles microphone mute and shows OSD card. |
| `Shift+XF86AudioMute` | Opens audio output switcher (`bar-audio`), even while locked. |
| Brightness up/down keys | Adjusts backlight smoothly and displays OSD card. |
| Bar coffee-cup icon (`idle_inhibitor`) | Highlights when active and prevents idle screen/lock/DPMS; dim when inactive. |

## Idle Chain, Sleep & Lock

Timers in `/etc/sway/config.d/23-hayato-screensaver.conf`: **150 s** screensaver, **300 s** lock, **360 s** panel power off.

| Step | Expected |
|---|---|
| Leave idle for 150 s | Screensaver (`hayato-screensaver`) starts; mouse/trackpad/touch dismisses it immediately. |
| Leave idle for 300 s | Session locks (`sway-lock`); screensaver exits underneath. |
| Leave idle for 360 s | Panel powers off (`output * power off`); backlight is off. |
| Press a key or move pointer | Panel powers back on (`resume`), lock screen stays active until password is entered. |
| Fullscreen video in Chromium/Firefox/Papers, or visible `mpv` window | Idle timers are inhibited (`/etc/sway/config.d/32-idle-inhibit.conf`). |
| `Alt+Shift+Escape` (or lid close / Lock key) | Locks screen (`sway-lock --wait`) and suspends (`sway-suspend`). After wake, panel is on and locked. |
| Night light across suspend | If enabled before sleep, `after-resume` runs `night-light resume` and screen stays warm after wake. |

## External Display (USB-C, Chromebook Targets)

| Step | Expected |
|---|---|
| Plug DisplayPort monitor into left and right USB-C ports | Both ports output video (`swaymsg -t get_outputs` lists `DP-1`). |
| Suspend and wake with monitor attached | Monitor wakes automatically (`hayato-dp-resume`) with windows intact on `DP-1`. |
| Display arrangement in Settings (`Alt+O`) | Left/above/mirror/single-screen modes apply immediately; saved layout persists across relogin. |
| `Alt+Ctrl+Shift+D` | Recovers internal panel directly if all outputs were turned off (`hayato-display --panel-on`). |

## Installer, APT & Recovery

| Step | Expected |
|---|---|
| `hayato installer` | Launches TUI installer wizard; refuses to overwrite the disk currently hosting the live root. |
| `sudo hayato installer apply --clone --confirm` (test disk only) | Clones running system cleanly; target boots independently after removing install media. |
| `sudo hayato-apt status` / `enable` | Shows/enables signed Cloudsmith APT repo (`debian/forky`) with valid keyring. |
| `sudo apt update && sudo apt full-upgrade --no-install-recommends` | Resolves cleanly without pulling unwanted recommends. |
| `sudo hayato-apt upgrade-from-github --dry-run` | Verifies PGP signature (`InRelease`) and SHA-256 hashes before touching packages. |
| `Alt+Escape` | Opens power menu (`hayato-power`: lock, suspend, hibernate, log out, reboot, shut down). |
| `ss -tunlp` | Shows `sshd` listening (if enabled) and `127.0.0.1:5900` only when VNC sharing is enabled (`custom/vnc` on Waybar, never `0.0.0.0:5900`). |

## Fonts, Multilingual Text & CLI Toolbox

| Step | Expected |
|---|---|
| `fc-list :lang=ar` | Returns Noto faces (`fonts-noto-core`). |
| `fc-list :lang=ja` | Empty by default (CJK is intentionally omitted to keep images small); installing `fonts-noto-cjk` enables CJK glyphs immediately. |
| Terminal shell & prompt | `cd /tmp && cd -` works cleanly; `ls`/`lt`/`cat` use `eza`/`bat`; Nerd Font glyphs render with no boxes. |
| `$EDITOR` and `$VISUAL` | Set to `nvim`; `vi` and `vim` resolve cleanly. |
| Core diagnostics | `ip -br addr`, `ip route`, `ping -c3 1.1.1.1`, `ping -c3 deb.debian.org`, `ss -tunlp`, `zip`/`unzip`, `strace -V`, `ncdu /tmp` all work. |
| `journalctl -b -p err --no-pager` | No unexpected error-priority lines beyond documented lazy bus-activation notes. |

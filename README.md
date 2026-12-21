<p align="center"><img src="https://raw.githubusercontent.com/Brunux/hayato-desktop/main/brand/social-preview.png" width="720" alt="Hayato - Debian for ARM Chromebooks &amp; Mainline ARM64. Keyboard first. Light. Fast. Fun."></p>

# Hayato (`0.8.0`)

A keyboard-first **Debian arm64** (`forky`) desktop OS for MediaTek ChromeOS Chromebooks and generic ARM64 systems, built for fast in-place `apt` upgrades and low memory overhead on 4-8 GB laptops.

**Website:** [brunux.github.io/Hayato](https://brunux.github.io/Hayato/) · **Brand:** [`desktop/brand/`](https://github.com/Brunux/hayato-desktop/tree/main/brand) · **Releases:** [GitHub Releases](https://github.com/Brunux/Hayato/releases) · **Contributing:** [CONTRIBUTING.md](CONTRIBUTING.md)

## At a Glance

| Area | Details |
|---|---|
| **Base** | Debian `forky` (`arm64`) with signed `.deb` packages via Cloudsmith APT & GitHub Releases |
| **Desktop** | Wayland `SwayFX` + `Waybar` + `foot` (`foot --server`), 17 built-in light/dark themes (Tokyo Night default) |
| **Targets** | `google-asurada` (MT8192), `google-kukui` (MT8183), `arm64-uefi`, `arm64-extlinux` |
| **Rust workspace** | 17 crates under `desktop/rust/` (multi-call `hayato` binary, GTK4 `hayato-filer`, `hayato-cassette`, `hayato-steam`, `hayato-streaming`, `hayato-notify`, and more) |
| **Default live user** | `brunux` (passwordless login: press **Enter**; `sudo` enabled) |
| **Motto** | Falconer emblem (golden eagle) · **light. fast. fun.** |

## Repositories

Hayato is organized as an umbrella repository pinning three focused public submodules so changes stay scoped to a single domain.

| Submodule | Repository | Owns |
|---|---|---|
| [`core/`](https://github.com/Brunux/hayato-core) | `Brunux/hayato-core` | Debian arm64 rootfs builder, pluggable boot backends (`depthcharge`, `uefi`, `extlinux`), APT tooling (`hayato-apt`), release sanitizer (`make-release.sh`), backup/restore, `10-core.sh` witness |
| [`desktop/`](https://github.com/Brunux/hayato-desktop) | `Brunux/hayato-desktop` | Wayland SwayFX session, 17-crate Rust workspace (`hayato`, `hayato-filer`, `hayato-cassette`, `hayato-steam`, `hayato-streaming`, `hayato-notify`), 17-theme engine, user manual (`01`–`13`), `30-desktop.sh` modular witnesses |
| [`devices/`](https://github.com/Brunux/hayato-devices) | `Brunux/hayato-devices` | `debian-arm64` packaged kernel (`linux-image-arm64`), `arm64-mainline` + composable Kconfig fragments, `mediatek-mt81`, declarative `devices/_template/`, `20-device.sh` witnesses |
| `.` (Umbrella) | `Brunux/Hayato` | Submodule pins, root `./build.sh` wrapper, landing site (`site/`), release notes (`docs/releases/`), hardware reports (`reports/`), design specs (`specs/`) |

## What's Inside

- **Keyboard-first Wayland desktop (`SwayFX` + `Waybar` + `foot`)**: 17 curated light/dark themes (`tokyo-night` default), dual-density layouts (compact keyboard + tablet touch mode), shared `foot --server` terminal windows, and consistent `Ctrl+1..5` / `Ctrl+Tab` / `Ctrl+PgDn` tab switching across hubs.
- **17-crate Rust workspace (`desktop/rust/`)**:
  - Core session & UI: `hayato-cli` (ships `hayato`), `hayato-ui`, `hayato-theme`, `hayato-notify`, `hayato-mcp`.
  - Productivity & desktop apps: `hayato-software` (22-section catalog, `pkg_guard` safety gate, 33 zero-root `~/.local/bin` installers), `hayato-filer` (native GTK4 file browser), `hayato-agent` (local `llama-server` console & tool router).
  - Sharing & phone integration: `hayato-share` (LAN HTTP + LocalSend v2), `hayato-connect` (zero-daemon TLS/WSS + KDE Connect).
  - Media, streaming & games: `hayato-cassette` + `hayato-music-core` (local & Spotify player), `hayato-streaming` (DLNA/UPnP casting to LG webOS TVs), `hayato-steam` (PICS depot lookup, QR sign-in, CDN downloads), `hayato-games` + `hayato-games-core` (RetroArch + 9 built-in HTML games).
  - Validation tool: `spike-sixel` (`foot` + `ratatui-image` sixel check, not shipped in packages).
- **Capture, Share & Streaming**: Unified Capture hub (`Alt+Ctrl+C`: Shot, Record, Camera, Scan/OCR/QR, Colour), Share hub (`Alt+Ctrl+U`: Send, Receive, Phone, QR), and DLNA/UPnP TV casting (`hayato streaming`).
- **Agents & Local Console**: Quake-style drop-down console (`` Alt+` ``) and Agents hub (`Alt+Shift+A`) covering coding agents, the local model console, and desktop MCP tools.
- **Games & RetroArch**: Slim RetroArch build plus 9 built-in games (**Breakout**, **Pong**, **Freeway**, **Asterix**, **Seaquest**, **Pac-Man**, **Frozen Bubble**, **Snake**, and **`/dev/zero`**), alongside `hayato-steam`.

## Essential Shortcuts

The primary modifier (`$mod`) is **Alt** (`Mod1`). The Chromebook **Search** key (`Super_L`) acts as a hardware alias for the root menu (`Alt+Space`).

| Key | Action |
|---|---|
| `Alt+Space` / `Search` | Main Hayato menu (`bar-menu`) |
| `Alt+Return` | Open terminal (`footclient` / `foot`) |
| `Alt+Shift+Return` | Open default web browser (`hayato-browser`) |
| `Alt+D` / `Alt+Shift+D` | Application launcher (`hayato menu apps`) / Command palette (`hayato menu run`) |
| `Alt+Tab` | Window switcher (`hayato menu window`) |
| `Alt+Q` | Close focused window |
| `Alt+Minus` / `Alt+Shift+Minus` | Show/hide scratchpad / Move window to scratchpad |
| `Alt+O` | Settings control center (`hayato-settings`) |
| `Alt+C` | Calculator (`hayato-calc`) |
| `Alt+M` / `Alt+Shift+M` | Toggle Cassette music player / Toggle mic mute |
| `` Alt+` `` / `Alt+Shift+A` | Toggle Quake agent console / Open Agents hub |
| `Alt+Ctrl+F` / `Alt+Shift+F` | Open Files hub / Open GTK4 Filer (`hayato-filer`) |
| `Alt+Ctrl+G` | Files · Find (`hayato menu files --tab find`) |
| `Alt+Ctrl+C` / `Alt+Shift+S` | Open Capture hub / Quick area screenshot |
| `Alt+I` / `Alt+Ctrl+R` | Capture · Scan (OCR/QR/translate) / Capture · Record |
| `Alt+Ctrl+U` / `Alt+Shift+V` | Open Share hub (`hayato share`) / VPN client (`hayato menu vpn`) |
| `Alt+Ctrl+V` / `Alt+Ctrl+E` / `Alt+Ctrl+T` | Clipboard history / Emoji picker / Translate selection |
| `Alt+Ctrl+N` / `Alt+Shift+N` | Notification history & DND / Quick notes |
| `Alt+,` / `Alt+Shift+,` / `Alt+Ctrl+,` | Act on newest notification / Dismiss newest / Dismiss all |
| `Alt+Ctrl+A` / `Alt+Ctrl+B` / `Alt+Ctrl+W` | Audio panel / Bluetooth panel / Network panel |
| `Alt+Ctrl+L` / `Alt+Escape` | Lock screen / Power menu |
| `Alt+Shift+T` / `Alt+Ctrl+Shift+T` / `Alt+Shift+W` | Interactive theme picker / Next theme / Next wallpaper |
| `Alt+/` / `Alt+?` | Keybindings (`hayato-keys`) / User manual (`hayato-learn`) |
| `Alt+Shift+C` | Reload Sway configuration |
| `Alt+Ctrl+Shift+D` | Emergency: turn internal panel back on (`hayato-display --panel-on`) |

> [!TIP]
> Inside any tabbed hub (`Software`, `Files`, `Capture`, `Share`, `Agents`), press **`Ctrl+1..5`**, **`Ctrl+Tab` / `Ctrl+Shift+Tab`**, or **`Ctrl+PgDn` / `Ctrl+PgUp`** to switch tabs.

## Flashing a Release Image

Releases ship four ARM64 targets built via the 3-stage Hybrid Matrix CI workflow (`.github/workflows/release.yml`):

| Image | Size | Target / Hardware | Kernel & Bootloader |
|---|---|---|---|
| **`google-asurada.img.xz`** | `6144 MiB` | Google Asurada Chromebooks (MT8192) | `mediatek-mt81` (`7.2.7`) + `depthcharge` |
| **`google-kukui.img.xz`** | `6144 MiB` | Google Kukui Chromebooks (MT8183: `kukui`, `krane`, `kodama`, `kakadu`, `katsu`, `jacuzzi`) | `mediatek-mt81` (`7.2.7`) + `depthcharge` |
| **`arm64-uefi.img.xz`** | `8192 MiB` | Generic ARM64 UEFI laptops, desktops, and VMs | Debian `linux-image-arm64` + `uefi` |
| **`arm64-extlinux.img.xz`** | `8192 MiB` | Generic ARM64 U-Boot / SBC boards | Debian `linux-image-arm64` + `extlinux` |

1. Download `<target>.img.xz` and `SHA256SUMS` from [GitHub Releases](https://github.com/Brunux/Hayato/releases).
2. Verify the checksum and flash to a microSD card or USB drive:
   ```sh
   sha256sum -c --ignore-missing SHA256SUMS
   xz -dc <target>.img.xz | sudo dd of=/dev/sdX bs=4M status=progress conv=fsync
   ```
3. Boot the external drive (on ChromeOS developer mode: `crossystem dev_boot_usb=1 dev_boot_signed_only=0`, then press **Ctrl+U** at boot). Sign in as `brunux` with an empty password (press **Enter**; `sudo` is enabled).
4. Optionally install to internal storage using the pure-Rust installer:
   ```sh
   hayato installer                                  # full-screen TUI wizard
   sudo hayato installer apply --clone --confirm     # headless live-clone install
   # Legacy manual fallback:
   CONFIRM=yes sudo /usr/libexec/hayato/install-emmc.sh
   ```

## In-Place Upgrades (`apt` & `hayato-apt`)

Every release publishes signed `.deb` packages (`hayato`, `hayato-core`, `hayato-device-*`, `linux-image-hayato-*`, `swayfx`, `workstyle`, `retroarch`) to both the Cloudsmith APT repository (`debian/forky`) and GitHub Releases:

```sh
sudo hayato-apt enable                              # enable signed Cloudsmith APT repo
sudo apt update && sudo apt full-upgrade --no-install-recommends
# Fallback directly from signed GitHub Releases (fails closed on signature mismatch):
sudo hayato-apt upgrade-from-github
```

## Clone & Build

```sh
git clone --recursive https://github.com/Brunux/Hayato.git
cd Hayato

DEVICE=google-asurada sudo ./core/scripts/00-deps.sh   # host build dependencies (Debian / Alpine)
DEVICE=google-asurada ./build.sh                       # kernel + desktop + rootfs + boot artifact
DEVICE=google-asurada sudo ./build.sh sd /dev/mmcblk1  # write image to removable SD/USB
```

> [!NOTE]
> If you cloned without `--recursive`, run `git submodule update --init --recursive` once before building or running checks.

| Command | Action |
|---|---|
| `./build.sh` | Build kernel, desktop, rootfs, and boot artifact (default) |
| `./build.sh kernel` | Build device kernel stage (`devices/scripts/build-kernel.sh`) |
| `./build.sh desktop` | Build and stage `swayfx`, `workstyle`, and `hayato` binaries |
| `./build.sh rootfs` | Build `hayato-core` `.deb`, debootstrap `forky` arm64, install kernel & desktop |
| `./build.sh debs [OUTDIR]` | Build `hayato`, `hayato-core`, and `hayato-device-*` `.deb` archives |
| `./build.sh image [IMG]` | Build sanitized disk image via configured `boot_type` |
| `./build.sh release [DIR]` | Build compressed `<target>.img.xz` release artifacts and `SHA256SUMS` |
| `./build.sh sd [DEV]` | Write image onto removable SD/USB (default `/dev/mmcblk1`) |
| `./build.sh emmc` | Install running system to internal eMMC |
| `./build.sh check [ARGS]` | Run modular health checks (`10-core.sh`, `20-device.sh`, `30-desktop.sh`) |
| `./build.sh validate` | Validate device manifests, core/device tests, bash syntax, rebrand guard, and `check-agents.sh` |
| `./build.sh check-dev` | Run `validate`, Rust fmt/clippy/tests, Python unit tests, and `shellcheck -S warning` |

## Develop Without Building an Image

Most UI and Rust changes do not require root, `debootstrap`, or a 6-8 GiB image build:

```sh
./build.sh check-dev
```

Run individual checks or a single desktop check module with `--only <domain>`:

```sh
./build.sh validate
desktop/scripts/check-desktop.sh --only theme
desktop/scripts/check-desktop.sh --only framework --only mcp
cargo fmt --all --manifest-path desktop/rust/Cargo.toml -- --check
cargo clippy --manifest-path desktop/rust/Cargo.toml --workspace --all-targets --locked -- -D warnings
cargo test --manifest-path desktop/rust/Cargo.toml --workspace --all-targets --locked
python3 -m unittest discover -s desktop/scripts/tests -p 'test_*.py'
```

Available desktop check domains under `desktop/scripts/checks/` are: `session-core`, `session-bar`, `session-tools`, `session-capture`, `session-apps`, `framework`, `games`, `theme`, `mcp`, `brand`, `fonts`, `display-audio`, `admin`, and `audio`.

For fast local release-like Rust iteration (no LTO, parallel codegen, incremental), use **`[profile.quick]`**:

```sh
cargo build --manifest-path desktop/rust/Cargo.toml --profile quick -p hayato-cli
```

Keep **`[profile.release]`** (`opt-level = 3`, `lto = "thin"`, `codegen-units = 1`, `panic = "abort"`, `strip = "symbols"`) for CI builds and shipped `.deb` packages. On 8-core ARM64 hosts, pin Cargo builds to big cores (`taskset -c 4-7`) and pass `-j 4` (or lower on 4 GB RAM hosts during linking).

## Adding a New ARM64 Board

All hardware support lives in [`hayato-devices`](https://github.com/Brunux/hayato-devices):

1. Copy `devices/devices/_template/` to `devices/devices/<codename>/`.
2. Set `deviceinfo_codename`, `deviceinfo_boot_type` (`extlinux`, `uefi`, or `depthcharge`), `deviceinfo_arch`, and `deviceinfo_dtb` in `deviceinfo`.
3. Choose `debian-arm64` (Debian `linux-image-arm64`) or `arm64-mainline` with composable Kconfig fragments (`chromebook-ec`, `qcom-laptop`, `rockchip-rk3588`, `rpi5`).
4. Add board-specific overlays under `devices/devices/<codename>/files/` and hardware witnesses in `check-device.sh`.

## Evidence & Docs

- **Screenshots:** [`docs/screenshots/`](docs/screenshots/)
- **Hardware test checklist:** [`docs/test-checklist.md`](docs/test-checklist.md)
- **Hardware reports:** [`reports/`](reports/)
- **Design specs & release notes:** [`specs/`](specs/) and [`docs/releases/`](docs/releases/)
- **Bundled user manual (on device):** `/usr/share/doc/hayato/01-welcome.md` through `13-streaming.md` (press `Alt+?`)

<p align="center"><img src="https://raw.githubusercontent.com/Brunux/hayato-desktop/main/brand/social-preview.png" width="720" alt="Hayato_ - Debian for ARM Chromebooks &amp; Mainline ARM64. Keyboard first. Light. Fast. Fun."></p>

# Hayato (`0.8.0`)

**Website:** [brunux.github.io/Hayato](https://brunux.github.io/Hayato/) · **Brand:** [`desktop/brand/`](https://github.com/Brunux/hayato-desktop/tree/main/brand) · **Releases:** [GitHub Releases](https://github.com/Brunux/Hayato/releases)

A **Debian arm64** (`forky`) desktop OS built for MediaTek ChromeOS Chromebooks
(`google-asurada` MT8192 & `google-kukui` MT8183) and generic ARM64 systems, organized
as an umbrella hub over three focused public repositories designed for clean ARM64
mainline porting, fast in-place `apt` upgrades, and low memory overhead on 4–8 GB laptops.

The name is a Japanese word for a falconer; the mascot is a **golden eagle**; the session defaults to
**Tokyo Night**; the promise is **light. fast. fun.** `desktop/brand/` is the source of the mark,
and `specs/026-hayato-rebrand.md` documents the brand system.

## Repositories

| Submodule | Repository | Owns |
|---|---|---|
| [`core/`](https://github.com/Brunux/hayato-core) | `Brunux/hayato-core` | Debian arm64 rootfs builder, pluggable boot backends (`depthcharge`, `uefi`, `extlinux`), APT repo tooling (`hayato-apt`), release sanitizer (`make-release.sh`), backup/restore, `10-core.sh` witness |
| [`desktop/`](https://github.com/Brunux/hayato-desktop) | `Brunux/hayato-desktop` | Wayland SwayFX session, multi-call Rust `hayato` TUI/CLI/installer/greeter/notify/MCP/Cassette/Filer suite, 17-theme engine, Nerd Font glyphs, user manual (`01`–`13`), `30-desktop.sh` witness |
| [`devices/`](https://github.com/Brunux/hayato-devices) | `Brunux/hayato-devices` | `debian-arm64` packaged kernel (`linux-image-arm64`), mainline Linux `arm64-mainline` + composable SoC Kconfig fragments, `mediatek-mt81`, declarative `devices/_template/`, `20-device.sh` witnesses |
| `.` (Umbrella) | `Brunux/Hayato` | Submodule pins, root `./build.sh` wrapper, landing site (`site/`), release notes (`docs/releases/`), hardware reports (`reports/`), design specs (`specs/`) |

## What's Inside

- **Keyboard-first Wayland desktop (`SwayFX` + `Waybar` + `foot`)**: 17 curated light/dark themes (Tokyo Night default), dual-density layouts (compact keyboard + tablet touch mode), minimal resident RAM footprint, and unified `Ctrl+Tab` / `Tab` navigation across every hub.
- **Hayato Software (`hayato menu software`)**: Intent-first catalog with **22 sections** and **190+ tools** (Web, Rust, Go, Python, Terminal power tools, Containers & Cloud, Databases & APIs, Offense & Defense Security, Math/Data/Writing, Electronics & 3D Maker, Media, Office, Games) pairing native Debian Forky `arm64` APT packages with **33 zero-root `~/.local/bin` installer scripts** and a pre-flight `pkg_guard` safety simulator protecting kernels and bootloaders.
- **AI Agents & Local Harness (`` Alt+` `` / `Alt+Shift+A`)**: Quake-style local AI console (with optional local Qwen model, web search/fetch, zero-idle-cost OS tools, and MCP integration) alongside the Agents hub for Claude Code, Codex, OpenCode, Gemini CLI, and GitHub Copilot.
- **Files & Filer (`Alt+Ctrl+F` / `Alt+Shift+F`)**: Fast keyboard Files hub (`Browse`, `Find`, `Contents`, `Places` with `fd`/`rg`) plus the native GTK4 **Filer** window (`hayato-filer`).
- **Cassette (`Alt+M`)**: Dual-source music player supporting local libraries and Spotify Connect with a modular interactive setup wizard (`hayato-cassette --setup`).
- **Capture, Share & Games**: Unified Capture/Studio (`Alt+Ctrl+C`: screenshots, screen/webcam recording, OCR/QR, colour picker), Share/Phone Connect (`hayato share`: ephemeral LAN QR & LocalSend v2), and the Games library (RetroArch + 9 built-in Phaser 3.90 Cyberdeck games including **Breakout**, **Pong**, **Freeway**, **Asterix**, **Seaquest**, **Pac-Man**, **Snake**, **Frozen Bubble**, and **`/dev/zero`** multiplayer hacking raids + USB/Bluetooth gamepad navigation).

## Essential Shortcuts

| Key | Action |
|---|---|
| `Alt+Space` | Main Hayato menu (Software, Files, Filer, Settings, Capture, Share, Agents, Games) |
| `Alt+Return` | Open terminal (`foot`) |
| `Alt+D` / `Alt+Tab` | Application launcher / window switcher |
| `Alt+Q` | Close focused window |
| `` Alt+` `` / `Alt+Shift+A` | Toggle AI Agent Console / open Agents hub |
| `Alt+Ctrl+F` / `Alt+Shift+F` | Open Files TUI hub / open GTK4 Filer |
| `Alt+M` | Toggle Cassette music player |
| `Alt+Ctrl+C` / `Alt+Shift+S` | Open Capture hub / area screenshot |
| `Alt+O` | Settings control center |
| `Alt+/` / `Alt+?` | Keybindings (`Help · Keys`) / bundled user manual (`Help · Manual`) |
| `Alt+Ctrl+Shift+T` | Cycle through the 17 built-in themes |

Inside any tabbed hub (`Software`, `Files`, `Capture`, `Share`, `Agents`, `Help`), use **`Ctrl+1..5`**, **`Ctrl+Tab` / `Ctrl+Shift+Tab`**, or **`Ctrl+PgDn` / `Ctrl+PgUp`** to switch tabs (plus plain **`Tab` / `Shift+Tab`** in `Software` and `Agents`).

## Flashing a Release Image

Releases ship four ARM64 targets built via our 3-stage Hybrid Matrix workflow:

| Image | Size | Hardware / Platform | Kernel & Bootloader |
|---|---|---|---|
| **`google-asurada.img.xz`** | `6144 MiB` | Google Asurada Chromebooks (MT8192: Acer Spin 513 `hayato`, `spherion`) | `mediatek-mt81` (`7.2.7`) + `depthcharge` |
| **`google-kukui.img.xz`** | `6144 MiB` | Google Kukui Chromebooks (MT8183: Lenovo Duet `krane`, `kodama`, `kakadu`, `katsu`, `jacuzzi`) | `mediatek-mt81` (`7.2.7`) + `depthcharge` |
| **`arm64-uefi.img.xz`** | `8192 MiB` | Generic ARM64 UEFI laptops, desktops, and VMs | Debian `linux-image-arm64` + `systemd-boot` |
| **`arm64-extlinux.img.xz`** | `8192 MiB` | Generic ARM64 U-Boot SBCs | Debian `linux-image-arm64` + `/boot/extlinux/extlinux.conf` |

1. Download `<target>.img.xz` and `SHA256SUMS` from [Releases](https://github.com/Brunux/Hayato/releases).
2. Verify checksum and write to a microSD/USB drive:
   ```sh
   sha256sum -c --ignore-missing SHA256SUMS
   xz -dc <target>.img.xz | sudo dd of=/dev/sdX bs=4M status=progress conv=fsync
   ```
3. Boot the external drive (on ChromeOS developer mode: `crossystem dev_boot_usb=1 dev_boot_signed_only=0`, then **Ctrl+U** at boot). Default live account: user `brunux`, passwordless login (press **Enter**; `sudo` enabled).
4. Optionally install onto internal storage with the pure-Rust installer:
   ```sh
   hayato installer                                  # full-screen TUI wizard (user, timezone, target disk)
   sudo hayato installer apply --clone --confirm     # headless live-clone install
   # Legacy manual fallback if needed:
   CONFIRM=yes sudo /usr/libexec/hayato/install-emmc.sh
   ```

## In-Place Upgrades (`apt` & `hayato-apt`)

Every release publishes signed `.deb` packages (`hayato`, `hayato-core`, `hayato-device-*`, `linux-image-hayato-*`, `swayfx`, `workstyle`, `retroarch`) to both the Hayato Cloudsmith APT repository and GitHub Releases:

```sh
sudo hayato-apt enable                              # enable signed Cloudsmith APT repo (debian/forky)
sudo apt update && sudo apt full-upgrade --no-install-recommends
# Fallback directly from signed GitHub Releases:
sudo hayato-apt upgrade-from-github
```

## Clone & Build

```sh
git clone --recursive https://github.com/Brunux/Hayato.git
cd Hayato

DEVICE=google-asurada sudo ./core/scripts/00-deps.sh   # host build dependencies (Debian / Alpine)
DEVICE=google-asurada ./build.sh                       # kernel + swayfx + workstyle + hayato + rootfs + kpart
DEVICE=google-asurada sudo ./build.sh sd /dev/mmcblk1  # flash microSD/USB
```

Useful `./build.sh` targets:
- `./build.sh kernel` — Build and stage device kernel (`devices/scripts/build-kernel.sh`)
- `./build.sh desktop` — Stage SwayFX, Workstyle, RetroArch, and Rust `hayato` binaries
- `./build.sh debs` — Package `hayato`, `hayato-core`, and `hayato-device-*` `.deb` archives
- `./build.sh rootfs` — Debootstrap Debian `forky` arm64 and install kernel + desktop
- `./build.sh image [IMG]` — Build sanitized disk image via configured `boot_type`
- `./build.sh release [DIR]` — Build sanitized, compressed `<target>.img.xz` release image and `SHA256SUMS`
- `./build.sh check` — Run modular health verification (`10-core.sh` + `20-device.sh` + `30-desktop.sh`)
- `./build.sh validate` — Validate devices, Kconfig fragments, shell scripts, and umbrella paths
- `./build.sh check-dev` — Run the full local contributor gate (validate, Rust fmt/clippy/tests, Python tests, `shellcheck`)

## Develop Without Building an Image

An image build needs root, `debootstrap`, and 6–8 GiB. Most code/UI changes only need the contributor checks:

```sh
git submodule update --init --recursive     # first time, or `git submodule init && git submodule update`
sudo ./core/scripts/00-deps.sh              # installs Rust toolchain, clippy, rustfmt, shellcheck
./build.sh check-dev                        # runs validate, Rust fmt/clippy/tests, Python tests & shellcheck
```

Or run individual checks directly:
```sh
./build.sh validate
cargo fmt --all --manifest-path desktop/rust/Cargo.toml -- --check
cargo clippy --manifest-path desktop/rust/Cargo.toml --workspace --all-targets --locked -- -D warnings
cargo test --manifest-path desktop/rust/Cargo.toml --workspace --locked
python3 -m unittest discover -s desktop/scripts/tests -p 'test_*.py'
shellcheck -S error core/scripts/*.sh core/boot/*.sh desktop/scripts/*.sh devices/scripts/*.sh
```

On 8-core ARM64 MT8192 hosts with 4 GB RAM, pin Cargo to big cores (`taskset -c 4-7`) and use `-j 1` (or `-j 2`) to prevent swap thrashing during linking. Every user-facing change ships with three witnesses: executable tests (`check-*.sh` + unit tests), a manual update in `desktop/uis/sway/files/usr/share/doc/hayato/`, and a rule in the owning repo's `AGENTS.md`.

## Submodule Pins

A checkout made without `--recursive` has no `submodule.*` keys, so run `git submodule init && git submodule update` once. Always commit and push inside the owning submodule (`core/`, `desktop/`, or `devices/`) first, verify `./build.sh validate`, and then bump the gitlink pin in `Hayato`.

## Adding a New ARM64 Board

All hardware support lives inside [`hayato-devices`](https://github.com/Brunux/hayato-devices):
1. Copy `devices/_template/` to `devices/<codename>/`.
2. Set `deviceinfo_boot_type` (`extlinux`, `uefi`, or `depthcharge`), `deviceinfo_arch`, and `deviceinfo_dtb`.
3. Select `debian-arm64` (Debian packaged `linux-image-arm64`) or `arm64-mainline` (composable Kconfig fragments `chromebook-ec`, `rockchip-rk3588`, `qcom-laptop`, `rpi5`) in `kernel`.
4. Place board-specific udev rules, services, or keymaps under `devices/<codename>/files/` and hardware witnesses in `check-device.sh`.

## Screenshots & Evidence

- Desktop, TUI launcher, themes, and hardware screenshots live in [`docs/screenshots/`](docs/screenshots/).
- Real hardware boot & `check-system` captures live in [`reports/`](reports/).
- Active design specs & release notes live in [`specs/`](specs/) and [`docs/releases/`](docs/releases/).

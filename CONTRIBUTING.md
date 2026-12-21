# Contributing to Hayato

Contributor guide for developing across the Hayato umbrella repository and its three focused submodules (`core/`, `devices/`, `desktop/`).

## At a Glance

| Repository | Owns | Start Here |
|---|---|---|
| [`core/`](core/) (`Brunux/hayato-core`) | Rootfs assembly, boot backends (`depthcharge`, `uefi`, `extlinux`), installers, backup/restore, `hayato-apt`, `10-core.sh` | `core/AGENTS.md` |
| [`devices/`](devices/) (`Brunux/hayato-devices`) | Kernel recipes (`mediatek-mt81`, `arm64-mainline`, `debian-arm64`), board overlays, `20-device.sh` | `devices/AGENTS.md` |
| [`desktop/`](desktop/) (`Brunux/hayato-desktop`) | SwayFX desktop, Waybar, manual chapters `01`–`13`, 17-crate Rust workspace (`desktop/rust/`), `30-desktop.sh` | `desktop/AGENTS.md` |
| `.` (`Brunux/Hayato`) | Submodule pins, root `./build.sh`, `site/`, `specs/`, `reports/`, `docs/releases/` | `AGENTS.md` |

Read `AGENTS.md` here and in the owning submodule before editing code.

## Setup

```sh
git clone --recursive https://github.com/Brunux/Hayato.git
cd Hayato

# If cloned without --recursive:
git submodule update --init --recursive

# Install host build dependencies, Rust toolchain, clippy, rustfmt, and shellcheck:
DEVICE=google-asurada sudo ./core/scripts/00-deps.sh
```

## Submodule Workflow

1. Make and verify your change inside the owning submodule (`core/`, `devices/`, or `desktop/`) on a topic branch.
2. Open and merge the pull request in that submodule repository first.
3. Bump the submodule gitlink pin in `Hayato` and run `./build.sh validate`.

> [!IMPORTANT]
> Never force-push `main`, and never commit host build artifacts (`REVISION`, `*.img*`, `*.nmconnection`).

## Local Checks (No Image Build Required)

Run the full contributor gate before opening a pull request:

```sh
./build.sh check-dev
```

`check-dev` runs:

1. `./build.sh validate` (`validate-devices.sh`, `core/tests/run.sh`, `devices/tests/run.sh`, `bash -n` syntax checks, `check-system.sh --help`, stale brand guard, and `scripts/check-agents.sh`).
2. `cargo fmt --all --manifest-path desktop/rust/Cargo.toml -- --check`.
3. `cargo clippy --manifest-path desktop/rust/Cargo.toml --workspace --all-targets --locked -- -D warnings`.
4. `cargo test --manifest-path desktop/rust/Cargo.toml --workspace --all-targets --locked`.
5. `python3 -m unittest discover -s desktop/scripts/tests -p 'test_*.py'`.
6. `shellcheck -S warning` over `build.sh`, `scripts/*.sh`, `core/scripts/*.sh`, `core/boot/*.sh`, `devices/scripts/*.sh`, and `desktop/scripts/*.sh`.

### Running Targeted Desktop Checks

On a live Hayato Sway session, run the full modular health check or target individual modules from `desktop/scripts/checks/` with `--only <domain>`:

```sh
./build.sh check --summary
desktop/scripts/check-desktop.sh --only theme
desktop/scripts/check-desktop.sh --only framework --only mcp
desktop/scripts/e2e-desktop.py --workspace 9
```

Available `--only` domains: `session-core`, `session-bar`, `session-tools`, `session-capture`, `session-apps`, `framework`, `games`, `theme`, `mcp`, `brand`, `fonts`, `display-audio`, `admin`, and `audio`.

### Cargo Profiles & ARM64 Hosts

`desktop/rust/Cargo.toml` defines two release-oriented profiles:

| Profile | Settings | Use When |
|---|---|---|
| `[profile.quick]` | Inherits `release`, `opt-level = 2`, `lto = false`, `codegen-units = 4`, `incremental = true` | Fast local iteration during development |
| `[profile.release]` | `opt-level = 3`, `lto = "thin"`, `codegen-units = 1`, `panic = "abort"`, `strip = "symbols"` | CI builds, release images, and `.deb` packages |

On 8-core ARM64 Chromebooks (`google-asurada`), pin Cargo builds/tests to the four big cores so the Wayland session stays responsive:

```sh
taskset -c 4-7 cargo build --manifest-path desktop/rust/Cargo.toml --profile quick -p hayato-cli -j 4
taskset -c 4-7 cargo test --manifest-path desktop/rust/Cargo.toml --workspace --locked -j 4
```

> [!TIP]
> On 4 GB RAM hosts, lower concurrency to `-j 1` or `-j 2` during release linking to avoid swap pressure.

## Engineering & Review Rules

- **English only**: all code, comments, docs, specs, and commit messages must be in English.
- **Three witnesses** for every user-facing change:
  1. Executable witness (`check-core.sh` / `check-device.sh` / `desktop/scripts/checks/*.sh` + unit tests).
  2. Documentation update in `desktop/uis/sway/files/usr/share/doc/hayato/` (`01`–`13`).
  3. Concise architectural rule in the owning repository's `AGENTS.md`.
- **UI/UX Design Gate**: any new visual surface or multi-step interaction change requires design review before coding (`80×24` & `152×45` grids, normal & tablet densities, single `Phase` enum, non-`Alt` inner bindings, and touch targets).
- **Release version alignment**: keep `VERSION`, `core/VERSION`, `desktop/VERSION`, `devices/VERSION`, and the `# Hayato (\`X.Y.Z\`)` heading in [README.md](README.md) aligned when tagging releases (`vX.Y.Z`).
- **Spec lifecycle**: spec files are numbered (`specs/NNN-*.md`) with states `draft`, `approved`, `in progress`, `shipped`, `merged`, or `dropped`.

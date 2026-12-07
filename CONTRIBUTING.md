# Contributing to Hayato

Hayato is organized as an umbrella repository (`Brunux/Hayato`) pinning three focused submodules:
- [`core/`](core/) (`Brunux/hayato-core`): rootfs assembly, boot backends (`depthcharge`, `uefi`, `extlinux`), installers, backup/restore, release sanitization, and `10-core.sh`.
- [`devices/`](devices/) (`Brunux/hayato-devices`): kernel recipes (`mediatek-mt81`, `arm64-mainline`, `debian-arm64`), board overlays, and `20-device.sh`.
- [`desktop/`](desktop/) (`Brunux/hayato-desktop`): SwayFX desktop, Waybar, manual chapters `01`–`12`, and the Rust workspace under `desktop/rust/`.

Read `AGENTS.md` in this repo and the `AGENTS.md` inside the submodule you are changing before editing code.

## Setup

```sh
git clone --recursive https://github.com/Brunux/Hayato.git
cd Hayato
# If you cloned without --recursive:
git submodule update --init --recursive

# Install build, Rust, and shellcheck dependencies (Debian / Alpine):
DEVICE=google-asurada sudo ./core/scripts/00-deps.sh
```

## Submodule Workflow

1. Make and test your change inside the owning submodule (`core/`, `devices/`, or `desktop/`) on a topic branch.
2. Open and merge the PR in that submodule first.
3. Update the submodule pin in the umbrella repository and run `./build.sh validate`.

## Local Checks (No Image Build Required)

Run the fast developer suite before opening a PR:

```sh
./build.sh check-dev
```

This runs `./build.sh validate` (shell syntax, device manifests, `core/tests/run.sh`, `devices/tests/run.sh`, `scripts/check-agents.sh`, and rebrand checks), `cargo fmt --check`, `cargo clippy -- -D warnings`, `cargo test`, the Python script tests, and `shellcheck -S error`. On a live Hayato Sway session, you can also run `./build.sh check --summary` and `desktop/scripts/e2e-desktop.py`.

On 8-core ARM64 Chromebooks (`google-asurada`), pin heavy Cargo runs to the four big cores so the Wayland session stays responsive:

```sh
taskset -c 4-7 cargo test --manifest-path desktop/rust/Cargo.toml --workspace --locked -j 4
```

## Three-Witness & Design Rules

- **All versioned artifacts must be in English** (code, comments, docs, specs, commit messages).
- **Three witnesses** for every user-facing change:
  1. Executable witness (`check-core.sh` / `check-device.sh` / `check-desktop.sh` + unit tests).
  2. Manual update in `desktop/uis/sway/files/usr/share/doc/hayato/` (`01`–`12`).
  3. Architectural rule in the owning repository's `AGENTS.md`.
- **UI/UX Design Gate**: any new visual surface or multi-step interaction change must go through design review (dual-grid `80×24` & `152×45`, dual-density normal & tablet, single `Phase` enum, non-`Alt` bindings) before coding.
- Keep `VERSION`, `core/VERSION`, `desktop/VERSION`, `devices/VERSION`, and the `# Hayato (\`X.Y.Z\`)` heading in `README.md` aligned when tagging releases.

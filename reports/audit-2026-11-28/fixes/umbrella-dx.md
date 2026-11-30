# umbrella-dx fixlog

Branches: umbrella `fix/audit-umbrella-dx` c6b2389; core `fix/audit-ci` 7d75313; desktop `fix/audit-ci` c8f3c32; devices `fix/audit-ci` 0e66672.

HI-021 | partial | c6b2389 | README title 0.7.0; umbrella.yml and release.yml verify now check the README title against VERSION. devices part (lib-devices.sh fallback, devices/VERSION) belongs to the devices package
HI-022 | fixed | c6b2389 | documented in README "Submodule Pins" and the AGENTS convention; `git submodule init` not run, per instructions. No `./build.sh doctor` added
HI-023 | fixed | 7d75313 c8f3c32 0e66672 c6b2389 | `shellcheck -S error` step in core, desktop (scripts job), devices and umbrella CI; shellcheck added to 00-deps.sh (apk and apt); README dev-host section. Severity is `error`; raise to `warning` once the backlog is clean. Could not run shellcheck here, so the gate may be red until CI says otherwise
HI-024 | partial | c8f3c32 | clippy and test now `--locked`; Swatinem/rust-cache@v2. NOT done: rust-version in Cargo.toml / rust-toolchain pin, GTK dev-package caching, running CI in the debian:forky container (desktop package, needs a decision on toolchain)
HI-025 | partial | c6b2389 | release.yml `rust-gate` job (fmt + `cargo test --workspace --all-targets --locked`) gates build-desktop and build-mt81-kernel, hence all images and publish. NOT done: snapshot test that renders with a different VERSION, invariant 8 extension (desktop package)
HI-026 | partial | c6b2389 | umbrella AGENTS.md manual range `01`-`07` -> `01`-`10`. Sub-repo corrections for their owners (below). No `check-agents` script added
HI-027 | fixed | c6b2389 | specs/hayato-connect.md -> specs/027-hayato-connect.md with contract fields, Status in progress (gap named), index row 027, so specs.yml now gates it
HI-028 | fixed | c6b2389 | new `shipped` state (code merged and released, hardware report pending) in specs/README.md section 2/9 and the specs.yml status case; 010-015, 021-024, 026 moved to shipped; 013 index text "7 themes" -> "16 themes". 007, 008, 009, 025 left in progress (no evidence in their files that code is complete)
HI-030 | partial | c6b2389 | README "Develop Without Building an Image" (fmt/clippy/test/validate/unittest/shellcheck, taskset note, witnesses). No `./build.sh check-dev`, no CONTRIBUTING.md
A-013 (release.yml step) | fixed | c6b2389 | publish job asserts, when should_publish=true, that release-files/InRelease has the PGP SIGNED MESSAGE and SIGNATURE armor and Release.gpg is non-empty

## Sub-repo AGENTS.md corrections for their owners (HI-026)
- core/AGENTS.md:71-74: the claim "drop `network.target` from `systemd-user-sessions.service` so greetd starts in parallel with NetworkManager" drifted (HI-004); restate what rootfs-setup.sh actually does after the core-boot fix.
- desktop/AGENTS.md:15-33 crate list: add `hayato-filer` (11 crates exist: cassette, cli, filer, games, games-core, mcp, music-core, notify, theme, ui, spike-sixel); desktop/rust/README.md:3-9 lists only cli/ui/theme.
- desktop/AGENTS.md:21: "generating 14 surface configs" -> 15 (`SURFACES: [Surface; 15]`, hayato-theme/src/store.rs:33).
- desktop/AGENTS.md:55 inv. 4: residents are not only cliphist/workstyle/gamepad (HI-020); list the real set.
- desktop/AGENTS.md:315 inv. 21: "custom/bluetooth 30 s, custom/vnc 10 s, network 10 s" -> network is 3 s and eight more pollers exist (HI-002).
- desktop/AGENTS.md:544 "docs `01`-`07`" -> `01`-`10`.
- desktop/AGENTS.md:485 heading "(No Hardcoded Paths!)" vs 49 tracked files with `/home/brunux`: document the literal as a build-time token (HI-029).
- inv. 15 (gamepad) "no polling" spirit drifted (HI-001).
- specs/013 "seven themes" body text (left unchanged, historical).

## Commands run
- `bash -n core-ci/scripts/00-deps.sh`: ok.
- Local replay of specs.yml contract fields and the index-vs-file status comparison for all specs 007-027: statuses match; 027 passes the field/witness greps.
- YAML: PyYAML absent; workflows checked by hand (indentation, no tabs).

## CI must verify
- shellcheck -S error may fail on existing scripts in all four repos (never run).
- release.yml `rust-gate` needs the same GTK/WebKit dev packages as rust.yml (copied); `Swatinem/rust-cache@v2` not pinned to a SHA.
- `needs: [verify, rust-gate]` relies on `failure()` ancestry to skip build-target/publish when the gate fails.
- umbrella.yml README grep uses escaped backticks inside double quotes.

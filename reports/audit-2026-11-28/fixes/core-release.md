# Fixlog: core-release (roadmap R4)

Worktree `/home/brunux/Dev/Hayato/.worktrees/core-release` (hayato-core), branch `fix/audit-core-release`, base `2f8c896`.

ID | status | commit | note
---|---|---|---
A-012 | fixed | d017508 | `upgrade-from-github` fails closed: it requires the keyring, `InRelease` and `Packages`. `InRelease` must verify with gpgv (or with gpg plus a `VALIDSIG` line). `Packages` must match the signed Release SHA256, and every selected `.deb` must match its signed Packages SHA256. This also runs in `--dry-run`. `SHA256SUMS` is now only a corruption check.
A-013 | fixed | d017508 | `build-repo --require-signature` (or `HAYATO_APT_REQUIRE_SIGNATURE=1`) dies when no `InRelease` is produced or when it does not verify against the shipped keyring. gpg import errors are no longer silenced, and an unsigned build prints a warning. The CI change is below.
A-017 | partial | 82303c0 | `dist_assert_clean` now fails on every path the sanitizer strips. Added excludes: `/var/log/journal/*`, `/root/.cache`, `/root/.local`, `/root/.config/gh`, Firefox, keyrings and Chromium session state. The allowlist of top-level home entries (`DIST_HOME_ALLOW`) only **warns**. Making it fatal needs an image built to confirm the list.
A-019 | fixed | 3fa82da | `dist_clear_outputs` removes `*.deb`, `SHA256SUMS` and `<device>.img[.xz]` from a reused OUTDIR before staging. It has a unit test.
A-020 | skipped | - | The fix lives in `install-emmc.sh`, which belongs to another package (orchestrator instruction). The other package needs to reuse backup EXCLUDES, exclude `$BUILD_ROOT`, and add `--one-file-system` plus a `/boot` pass.
A-023 | partial | e6af3f3 | Adds `Depends: rsync, e2fsprogs, dosfstools, parted, kmod, initramfs-tools, gpgv` (gpgv also added to base.list, because image builds use `dpkg -i`) and `Recommends: cgpt, vboot-kernel-utils, depthcharge-tools`. The zram, sysctl, resume, depthcharge-tools and hayato.sources files are now conffiles. Not done: a full audit of every binary the scripts call (pigz, sgdisk, gh) against packages/*.list.
A-024 | partial | 7b18a16 | Adds `umask 077` and a secrets warning in the script header and the backup README (with a `gpg -c` hint). needs-decision: should `backup-system.sh` and `restore-system.sh` gain built-in `BACKUP_ENCRYPT=gpg`, and with what passphrase UX?
A-025 | partial | d017508, 82303c0, 3fa82da, 7b18a16 | Added tests: signed build-repo with a throwaway key, plus tampered .deb, tampered Packages, tampered InRelease, wrong key, missing keyring, missing Packages and an unlisted .deb; dist_assert_clean rejection cases for each credential path; rsync through the exclude file; dist_clear_outputs; a static backup umask check. Not done: the boot_install, hook, install-kpart and restore round-trip witnesses, which belong to other packages (boot/, install-kpart).
G-019 | fixed | 82303c0 | Connect `~/.config/hayato/connect` and `~/.local/share/hayato/connect`, `~/.config/hayato/cassette/spotify.json`, `~/.cache/hayato` and the Chromium profile are now in DIST_EXCLUDES, dist_sanitize and dist_assert_clean. The shipped Chromium seed (First Run, Local State, Default/Preferences) stays through `+ ` rsync rules, which were checked against a real rsync run.

AGENTS.md (core) rules added: the signed upgrade chain and "a published release always carries InRelease"; "each sanitized path is also asserted"; make-release clears its outputs; hayato-core Depends must be in base.list; the Tests section now lists the hayato-apt signing cases.

## Commands run
- `bash -n` on every touched script and test: OK.
- `HAYATO_DEVICES_DIR=... HAYATO_DESKTOP_DIR=... taskset -c 4-7 bash tests/run.sh`: **core tests passed** (apt 48, cgpt 18, dist 107, lib 29, wifi 17; 0 failed). Baseline before the changes was also green.
- Rejection reasons were checked by hand: wrong key gives "GPG signature verification failed", a tampered .deb gives "does not match the signed Packages index", a tampered Packages gives "does not match the signed Release", and a modified InRelease gives a signature failure.
- rsync `+ `/`- ` prefixes in `--exclude-from` were checked on a scratch tree.

## CI must verify / needed changes
- **Umbrella `.github/workflows/release.yml`** (another package; umbrella-dx reportedly added the InRelease assertion): when `should_publish == 'true'`, call `./core/scripts/hayato-apt.sh build-repo --require-signature release-files`, or set `HAYATO_APT_REQUIRE_SIGNATURE=1`. Preview or fork runs without the secret should keep the plain call. With require-signature on, the CI signing key **must** be in `core/apt/hayato-archive-keyring.gpg`, or publishing stops. That is intended, because clients would reject the release anyway.
- Releases must keep uploading `Packages` and `InRelease`. `upgrade-from-github` now downloads `Packages` and refuses a release without it, so **releases published before this change (unsigned or without Packages) can no longer be installed through upgrade-from-github**.
- The gpgv path ran only in CI or on the device: this host has no gpgv, so the local tests exercised the gpg `VALIDSIG` fallback.
- No Rust was touched.
- Residual: `hayato-apt enable` merges the Cloudsmith key into the same keyring, so an InRelease signed by the Cloudsmith key is also accepted by upgrade-from-github. Owner check: is that intended?

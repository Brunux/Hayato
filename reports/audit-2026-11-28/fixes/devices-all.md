# Fixlog: devices-all (branch fix/audit-devices-all)

B-001 | fixed | 27c2c64 | cache only after 3 consecutive EIOs, success resets, capacity never cached, 5 min TTL; patch hunks hand-edited, NOT build-tested
B-002 | fixed | 44ca892 | owner: keep mt8186 patches; documented as reserved for future google-corsola, count fixed
B-003 | fixed | d81f696 | validate dry-runs the series with git apply (no fuzz) against HAYATO_KERNEL_SRC or $SRC_DIR/linux-<ver>; SKIP when absent; 6 tests
B-004 | partial | e4414e6 | AGENTS.md provenance rule + known-gap note; reason/boards for GENPD_FLAG_NO_STAY_ON still unknown (needs hardware)
B-005 | fixed | e4414e6 | kukui reads /boot/config-$(uname -r), falls back to /proc/config.gz, skip instead of info
B-006 | fixed | e4414e6 | asurada uses /boot/config-$(uname -r)
B-007 | fixed | e4414e6 | irq-balance service check plus per-group eMMC/SD/xhci assertions (fail on CPU0)
B-008 | partial | e4414e6 | check that cros_ec_buttons keeps its SW= bitmap + AGENTS rule; cannot detect a keyd grab directly, needs hardware verification
B-009 | fixed | e4414e6 | conffiles for /etc overlay, keyd try-restart, update-initramfs when modules added, postrm
B-010 | fixed | e4414e6 | Depends from packages.list (keyd, i2c-tools, firmware-*)
B-011 | fixed | 44ca892 | devices/_common/files (irq-balance script+unit, per-board irq-balance.conf), stage_device_files, no-common opt-out; keyd maps stay per board (ids differ)
B-012 | fixed | e4414e6 | config.aarch64 THP madvise; THP check in both boards (config change needs a kernel build to confirm)
B-013 | fixed | e4414e6 | files/usr/lib/systemd/system-sleep/hayato-dp-mux (root); dp-resume sudo now best effort; check dropped $HOME candidate; validator checks hook is 0755
B-014 | fixed | e4414e6 | template depthcharge block matches asurada, template check has fail(), validator loads _template, AGENTS note
B-015 | partial | c4aad4f | needs kernel build + hardware; follow-up documented in AGENTS.md
HI-021 (devices part) | fixed | e4414e6 | devices/VERSION=0.7.0, resolve_hayato_version fails instead of 0.6.0 fallback, tests

## Commands
- bash tests/run.sh : 47 + 47 tests, 0 failed (lib-devices and validate suites)
- ./scripts/validate-devices.sh : passed (patch dry-run SKIPPED, no kernel tree)
- bash -n on all scripts/tests/check-device.sh : ok. No patch(1) or shellcheck on host; B-003 uses git apply.

## CI / hardware must verify
- sbs-battery-cache-unsupported.patch applies (hunks hand-written, counts script-checked) and compiles on 7.2.7; check journal/touchpad lag with charger, and that a transient EIO recovers within 5 min.
- THP=madvise config: run build-kernel config drift check.
- Run validate with HAYATO_KERNEL_SRC=<pristine 7.2.7 tree> once; git apply is stricter than build-kernel's patch.
- dpkg upgrade behaviour of conffiles/postinst/postrm on a device; system-sleep hook on a real resume.
- B-015, B-004, B-008 hardware verification.
- Umbrella/CI: README title and VERSION gates (HI-021) belong to other packages; devices/VERSION must be bumped with releases.

## Orchestrator verification (2026-11-29)
- B-001: `sbs-battery-eio-is-no-data.patch` then `sbs-battery-cache-unsupported.patch` apply cleanly with `git apply` against the real v7.2.7 `drivers/power/supply/sbs-battery.c` (fetched from git.kernel.org stable). Logic reviewed: caching only after 3 consecutive EIOs, `capacity` never cached, a 5 min TTL, and indices bounded by `BITS_PER_LONG`. Nit: one shared `unsupported_since` means a property cached later expires with the first one (harmless, just an extra EC read). Not compiled (no gcc on host): CI/kernel build must compile it. Touchpad-lag-with-charger test still pending on hardware.

## Round 2 (owner decisions)
- tests/run.sh: 60 + 54 passed; validate passes.
- REQUIRED core change (core/scripts/build-rootfs.sh:92-96): replace
  `cp -a "$DEVICE_DIR/files" "$ROOTFS/tmp/device-files"` with
  `stage_device_files "$ROOTFS/tmp/device-files"` (lib-devices.sh is already sourced via the devices library; DEVICE_DIR must be loaded), keeping the chown/chmod lines, and run it also when the board has no files/ dir. Until then images lose the irq-balance script/unit from the rootfs overlay (the device deb still ships them). Backward compatible: board files win.
- Installed layout unchanged except /etc/hayato/irq-balance.conf (new, per board).

# Lane B - Devices & kernel (read-only audit, 2026-11-28)

Scope: `devices/` only. Baseline: `bash devices/tests/run.sh` = 30/30 pass, `validate-devices.sh` passes.
Live host: google-asurada, 7.2.7-mt81. Live `/boot/config-7.2.7-mt81` vs `kernels/mediatek-mt81/config.aarch64`:
27 differing lines, all toolchain probes (Alpine clang 23.1.1 vs Debian clang 21.1.8); no functional drift.
Live keyd / udev / unit / IRQ routing match the repo files.

### B-001 SBS cache patch makes one transient EIO permanent until reboot
- Severity: P1
- Confidence: suspect
- Where: devices/kernels/mediatek-mt81/patches/sbs-battery-cache-unsupported.patch (hunk at `sbs_get_property`), sbs-battery-eio-is-no-data.patch
- Evidence:
  ```
  } else if (!chip->is_present || ret == -EIO) {
  +	if (ret == -EIO && psp < BITS_PER_LONG)
  +		set_bit(psp, &chip->unsupported);
  +	if (psp < BITS_PER_LONG && test_bit(psp, &chip->unsupported)) return -ENODATA;
  ```
  The bit is never cleared (no resume, no present-change, no timeout). The patch is global to the generic sbs-battery driver, so it also hits google-kukui.
- Failure scenario: the EC returns EIO once for `capacity`/`voltage_now`/`status` (EC busy right after resume, tunnel not ready, or battery briefly absent). That property then answers ENODATA for the rest of the boot. UPower shows a stale or missing percentage and the critical-battery action never fires. The commit text says "capacity and status keep being read", but only if they never EIO once.
- Fix direction: only cache the properties known to be unimplemented (a static allowlist: time_to_empty_now, charge_full, temp, ...) or clear `unsupported` on resume and on presence change. Add an AGENTS.md rule: "kernel patches that change a generic driver must be gated to the known-bad properties or board".
- Verdict: PLAUSIBLE — bit is set on any EIO and never cleared (no other 'unsupported' reference in devices/kernels), patch is in the shared mediatek-mt81 series (kukui too); documented decision in devices/AGENTS.md:34-43 which assumes EIO == unimplemented; sbs i2c retries reduce but do not eliminate transients; live capacity/status/voltage read fine after 1h uptime. Keep P1.

### B-002 Five MT8186/corsola patches ship in the shared kernel but no board uses them; AGENTS.md says 8 patches, series has 10
- Severity: P2
- Confidence: confirmed
- Where: devices/kernels/mediatek-mt81/patches/series:2-6, devices/AGENTS.md ("`7.2.7` + 8 out-of-tree patches"), devices/README.md ("MT8192/MT8186/MT8183 patches")
- Evidence:
  ```
  mt8186-enable-dpi.patch   (arch/arm64/boot/dts/mediatek/mt8186-corsola.dtsi)
  mt8186-ASoC-hdmi-codec-Add-event-handler-for-hdmi-TX.patch (include/sound/hdmi-codec.h, sound/soc/codecs/hdmi-codec.c)
  mt8186-drm-bridge-it6505-Add-audio-support.patch, mt8186-ASoC-mediatek-mt8186-make-FE-nonatomic-and-no_pcm.patch, mt8186-SoC-...-correct-the-HDMI-widgets.patch
  ls devices/devices/  ->  arm64-extlinux arm64-uefi google-asurada google-kukui _template   (no corsola)
  ```
- Failure scenario: every 7.2.x rebase must re-resolve 5 patches (about 500 lines, one touching the public `hdmi-codec.h` ops API used by all ASoC boards) for hardware Hayato does not ship. A conflict in one blocks the asurada/kukui kernel. The docs miscount, so a maintainer cannot tell which patch is for which board.
- Fix direction: drop the mt8186 patches until a corsola device exists, or add `devices/google-corsola`. Add a rule: each patch in `series` carries a `# board:` comment and AGENTS.md lists the real count, or avoid hard-coding it.

### B-003 "Every patch must apply cleanly" is not enforced by validate-devices.sh or the tests
- Severity: P2
- Confidence: confirmed
- Where: devices/scripts/validate-devices.sh:34-39, devices/scripts/build-kernel.sh:46-51
- Evidence:
  ```
  [ -f "$kdir/patches/$p" ] || err "... references missing patch: $p"      # existence only
  patch -d "$KERNEL_SRC" -p1 --no-backup-if-mismatch <"$KERNEL_PATCH_DIR/$p"   # no --dry-run, no -N; fuzz accepted silently
  ```
- Failure scenario: a bump of `kernels/mediatek-mt81/version` (e.g. 7.2.7 to 7.3.x) passes `./build.sh validate` and CI (`devices.yml`). It fails about 40 minutes into the kernel build, or `patch` applies a hunk with fuzz at the wrong spot (DTS hunks in `mt8192-asurada.dtsi` are context-sensitive). The AGENTS.md rule has no executable witness.
- Fix direction: add an opt-in `validate --patches` step that downloads the tarball (or uses a cached tree) and runs `patch --dry-run -F0`, or `git apply --check`. Add a test case per the AGENTS.md "add a case when the validator learns a rule" rule.

### B-004 mtk-pmdomain.patch sets GENPD_FLAG_NO_STAY_ON on every MediaTek power domain, undocumented
- Severity: P2
- Confidence: suspect
- Where: devices/kernels/mediatek-mt81/patches/mtk-pmdomain.patch:15; not mentioned in AGENTS.md
- Evidence: `+	pd->genpd.flags |= GENPD_FLAG_NO_STAY_ON;` inside `scpsys_add_one_domain()`, applied to all domains of all SoCs. The only trace of it in the repo is the file itself.
- Failure scenario: a domain that firmware left on and no driver claims (display or audio before its driver binds, a non-Linux-owned domain) is powered off at `sync_state`. The effect is board-specific (asurada vs kukui) and will show only on a driver-probe-order change after a rebase. The reason for the flag is not recorded, so nobody can tell later whether upstream made it unnecessary.
- Fix direction: record the symptom it fixes and the boards it was tested on in the patch header and AGENTS.md ("kernel patch X: why / which board / when to drop"). Re-test after each version bump.

### B-005 google-kukui kernel-tuning check reads /proc/config.gz, which is absent here, so the HZ assertion never runs
- Severity: P2
- Confidence: confirmed
- Where: devices/devices/google-kukui/check-device.sh (section "Kernel Optimizations"); kernels/mediatek-mt81/config.aarch64 (`CONFIG_IKCONFIG=m`, `CONFIG_IKCONFIG_PROC=y`)
- Evidence:
  ```
  _hz="$(zcat /proc/config.gz 2>/dev/null | sed -n 's/^CONFIG_HZ=//p' | head -n1)"
  ... else info "CONFIG_HZ check skipped (/proc/config.gz unreadable)"
  live: ls /proc/config.gz -> No such file or directory   (IKCONFIG is a module, not loaded)
  ```
- Failure scenario: a kukui kernel built with HZ=250 reports no warning or failure; the check is always "info skipped". AGENTS.md says `mediatek-mt81` carries "strict HZ=1000 / MGLRU / schedutil assertions in check-device.sh". Asurada does this through /boot/config-*, kukui does not.
- Fix direction: copy the asurada approach (`/boot/config-$(uname -r)`), or set `CONFIG_IKCONFIG=y`. Shared kernel assertions should live once (a helper in the device library), not per board.

### B-006 google-asurada config check inspects the first /boot/config-*, not the running kernel
- Severity: P2
- Confidence: confirmed
- Where: devices/devices/google-asurada/check-device.sh ("Kernel Optimizations")
- Evidence: `_kcfg="$(ls -1 /boot/config-* 2>/dev/null | head -1)"` then greps HZ=1000, LRU_GEN, schedutil.
- Failure scenario: after a kernel upgrade two configs exist (`config-7.2.7-mt81`, `config-7.2.8-mt81`). The glob sorts the old one first, so the check certifies the old config while the new kernel (for example one built with HZ=250) runs. The pass message names the file, but the test cannot fail for the booted kernel.
- Fix direction: use `/boot/config-$(uname -r)`, or skip with a message when it is missing.

### B-007 asurada IRQ checks miss the eMMC controller and the irq-balance unit; shipped quirk is partly unwitnessed
- Severity: P2
- Confidence: confirmed
- Where: devices/devices/google-asurada/check-device.sh ("Storage & IRQ Tuning"); devices/devices/google-asurada/files/usr/local/sbin/hayato-irq-balance
- Evidence:
  ```
  check:   _mmc_irq=$(awk '$NF == "11f70000.mmc" ...)  -> labelled "microSD IRQ"
  script:  11f70000.mmc -> CPU2, 11f60000.mmc -> CPU3, xhci -> CPU4
  live:    270 ... 11f70000.mmc (SD, has a "cd" line)    271 CPU0=1964 CPU3=124105 11f60000.mmc  <- eMMC, root fs, never checked
  ```
  Only the first `xhci-hcd:usb*` IRQ is checked (the script routes all). Kukui, by contrast, asserts `check_svc hayato-irq-balance`; asurada does not.
- Failure scenario: if the unit is disabled, fails (`PrivateNetwork`/sandbox change) or its awk pattern stops matching, the eMMC (root device, the heaviest storage source) stays on CPU0. The touchpad-lag regression the script exists to prevent returns, and the check stays green as long as the idle SD slot is routed.
- Fix direction: check `hayato-irq-balance.service` and each of the three IRQ groups (`11f60000`, `11f70000`, every xhci). Rule: every script shipped in `files/` has a check that fails when its effect is missing.

### B-008 keyd [ids] exclusion hashes are not asserted, and the live journal cannot confirm them
- Severity: P2
- Confidence: suspect
- Where: devices/devices/google-asurada/files/etc/keyd/default.conf:`[ids]` (`-0000:0000:c68a2d8e`, `-0000:0000:3c5e67dc`); devices/devices/google-asurada/check-device.sh (keyd block)
- Evidence: the check asserts `sleep =` is absent and `leftmeta = f20` is present, plus "a DEVICE: match" line. The live journal shows `match 0000:0000:ab51e20b (cros_ec)` and four "ignoring" lines, but cros_ec_buttons and the headset jack appear in neither list, so the hashes are unproven. The config comment says they change if a kernel update changes the device name, key count or masks.
- Failure scenario: after a kernel bump the hashes change. keyd grabs `cros_ec_buttons` and the headset node, and its virtual device drops EV_SW. The lid switch and tablet-mode events are lost, so suspend-on-lid-close and tablet rotation stop. The device check still says "keyd matched its keyboard".
- Fix direction: add checks that `/proc/bus/input/devices` has no `keyd virtual` clone of `cros_ec_buttons`, and that `SW_LID` is still reported. Add the AGENTS.md rule "keyd ids must be re-validated per kernel bump".

### B-009 hayato-device deb: /etc files are not conffiles; keyd and initramfs are never refreshed on upgrade
- Severity: P2
- Confidence: confirmed
- Where: devices/scripts/lib-devices.sh:278-317 (`package_device_deb`); `/var/lib/dpkg/info/hayato-device-google-asurada.*` on the live host has only `.list`, `.md5sums`, `.postinst`
- Evidence:
  ```
  Package: hayato-device-$DEVICE ... Provides/Conflicts/Replaces: hayato-device
  (no DEBIAN/conffiles, no prerm, no postrm; postinst appends to /etc/initramfs-tools/modules)
  ```
  `dpkg-deb --build` (unlike debhelper) does not auto-create conffiles.
- Failure scenario: (a) a user edits `/etc/keyd/default.conf` or the sway-bound keymap and the next `apt upgrade` overwrites it silently, with no dpkg prompt. (b) An upgraded `default.conf` is not applied until reboot, because keyd reads its config only at start and the postinst never reloads it. (c) A new `modules-initfs` entry is appended but `update-initramfs` is not run, so it does not take effect until the next kernel install. (d) Removal or board switch leaves the old modules in `/etc/initramfs-tools/modules`.
- Fix direction: generate `DEBIAN/conffiles` for `etc/keyd/*`, `etc/udev/rules.d/*` and the unit; add postinst `keyd reload` or restart plus `update-initramfs -u` when the module list changed; add prerm and postrm to undo the module lines. Rule to add: device deb must declare conffiles for everything under `/etc` and ship its own prerm and postrm.

### B-010 hayato-device deb declares no Depends for what its overlays need
- Severity: P2
- Confidence: likely
- Where: devices/scripts/lib-devices.sh:278-294 (control file); devices/devices/google-asurada/packages.list (keyd, i2c-tools, cgpt, ...)
- Evidence: control has Package/Version/Architecture/Maintainer/Provides/Conflicts/Replaces only. `packages.list` is consumed at rootfs build time only (`core/scripts/build-rootfs.sh:86`).
- Failure scenario: `apt install hayato-device-google-asurada` on a Debian arm64 host, or an install after `apt autoremove` has removed `i2c-tools`, gives a package that ships the `hayato-dp-mux` udev rule and the keyd keymap without `i2c-tools` or `keyd`. The rule runs, and `hayato-dp-mux` exits 0 silently (`[ -x "$I2CSET" ] || exit 0`), so a right-port monitor gets no picture with no log line.
- Fix direction: generate `Depends:` from the board's `packages.list` (at least keyd, i2c-tools, firmware-*), or document that the deb is image-only.

### B-011 Per-board duplication of generic quirks (keyd map, irq-balance, unit) and divergent tuning between boards
- Severity: P2
- Confidence: likely
- Where: devices/devices/google-{asurada,kukui}/files/etc/keyd/default.conf, .../usr/local/sbin/hayato-irq-balance, .../etc/systemd/system/hayato-irq-balance.service
- Evidence: `diff` of the two keyd maps (comments stripped) differs only in the order and membership of 3 USB ids (kukui adds 18d1:5022, 502d; asurada lacks them). The units differ only in the `Description` string. `hayato-irq-balance` differs only in MMC addresses, and asurada also routes xhci to CPU4; kukui has no USB routing, and its check warns only on exactly `0` while asurada's warns on `0|0-*`.
- Failure scenario: a keymap fix (such as the `leftmeta = f20` or `[ids]` change) applied to one board is forgotten on the other. Kukui already misses the USB-drive touchpad-lag fix, and a third MT81 board would copy-paste a third variant.
- Fix direction: keep one shared keymap and irq-balance in `kernels/mediatek-mt81` or a `devices/_common/` overlay merged by `package_device_deb`; boards supply only the IRQ table. Add an AGENTS.md rule that overlay files common to two or more boards go in the shared overlay.

### B-012 mediatek-mt81 defaults to THP=always while AGENTS.md lists THP=madvise as a shared OS requirement; only the cmdline compensates
- Severity: P2
- Confidence: confirmed
- Where: devices/kernels/mediatek-mt81/config.aarch64:1064-1065; devices/devices/google-{asurada,kukui}/kernel-cmdline.conf
- Evidence:
  ```
  CONFIG_TRANSPARENT_HUGEPAGE_ALWAYS=y
  # CONFIG_TRANSPARENT_HUGEPAGE_MADVISE is not set
  ```
  (arm64-mainline `base.config` has `..._MADVISE=y`). Live: `transparent_hugepage=madvise` on the cmdline gives `always [madvise] never`. No check asserts it.
- Failure scenario: booting the kernel with a hand-edited or reset cmdline (extlinux entry, kpart rebuilt by a tool that drops `kernel-cmdline.conf`, a recovery shell) gives THP=always on a 4 GB zram device. This causes compaction stalls and RSS growth, against the documented design.
- Fix direction: set `CONFIG_TRANSPARENT_HUGEPAGE_MADVISE=y` in `config.aarch64`, and add `/sys/kernel/mm/transparent_hugepage/enabled` to both board checks.

### B-013 DP resume hook depends on passwordless sudo and only runs from the swayidle after-resume chain
- Severity: P2
- Confidence: likely
- Where: devices/devices/google-asurada/files/usr/local/bin/hayato-dp-resume ("sudo -n /usr/local/sbin/hayato-dp-mux"); desktop/uis/sway/files/etc/sway/config.d/23-hayato-screensaver.conf:73; check-device.sh looks for the legacy `$HOME/.config/bin/hayato-dp-resume`
- Evidence: the script comment says "this image's default account has passwordless sudo". On failure: `log "could not set the crosspoint for $alt"; exit 0`. The board crosspoint reset after resume (chip goes back to 0x21) is restored only if a sway session with swayidle is running.
- Failure scenario: (a) a user without NOPASSWD sudo, or after the security lane tightens sudo, resumes to a black external monitor with only a syslog line. (b) A suspend from the greeter/VT, or a session where swayidle is not running, never restores the crosspoint. A board-level hardware reset is handled in a user-session hook instead of a `system-sleep` hook next to the udev rule.
- Fix direction: ship `/usr/lib/systemd/system-sleep/hayato-dp-mux` (root, runs `hayato-dp-mux` only) for the crosspoint, and keep the sway part only for the link retrain. Drop the `$HOME/.config/bin` candidate from the check. Rule: board hardware resets use system-sleep, not user idle chains.

### B-014 _template and AGENTS.md "6 steps" do not cover a monolithic-config board or a correct depthcharge deviceinfo
- Severity: P2
- Confidence: likely
- Where: devices/devices/_template/deviceinfo (`# deviceinfo_cgpt_kpart="true"`), devices/devices/_template/check-device.sh, devices/AGENTS.md "How to Add a New Mainline Board", devices/scripts/validate-devices.sh:56-60
- Evidence:
  ```
  template:       # deviceinfo_cgpt_kpart="true"      real boards: deviceinfo_cgpt_kpart="/boot/vmlinuz.kpart"
  template check: section/ok only; no fail() path (it cannot fail)
  validator:      [ -f deviceinfo ] && [ -f kernel ] && [ -f check-device.sh ]   # template content never validated
  ```
  The 6 steps assume `arm64-mainline` (fragments). `google-asurada` and `google-kukui` (the only depthcharge boards) use the monolithic `mediatek-mt81` flavor, which the steps do not describe. Fields the real boards need are missing from the template (`deviceinfo_chassis`, `deviceinfo_drm`, `deviceinfo_disable_dhcpd`, `deviceinfo_generate_depthcharge_image`). The path is `devices/devices/<codename>/` while the text says `devices/<codename>/`.
- Failure scenario: a contributor following AGENTS.md alone gets a depthcharge board with a wrong kpart path (`true` is a path value in the core library), no `generate_depthcharge_image`, and a check that always passes. The first test is a failed boot on real hardware. The template is never exercised by `validate`.
- Fix direction: make the template's depthcharge block match asurada, and have the validator run `load_device_context` on a copy of the template. Add an AGENTS.md note "depthcharge board: copy google-asurada, not the template" and a template check with at least one `fail`.

### B-015 anx7625 i2c write errors at every boot on the external-display bridge node
- Severity: P2
- Confidence: suspect
- Where: devices/kernels/mediatek-mt81/patches/mt8192-asurada-external-display.patch (`anx_bridge_dp: bridge@58`, `anx7625_dp_pins` output-low on GPIO8/9)
- Evidence (live `dmesg`):
  ```
  [    0.918964] dummy 7-003f: [drm:anx7625_reg_write] *ERROR* fail to access i2c id=3f
  [    0.919079] dummy 7-003f: [drm:anx7625_reg_write] *ERROR* fail to write i2c id=3f
  ```
  Bus 7 is the bridge from the patch (`i2c7`, reg 0x58). The pinctrl default drives `enable-gpios`/`reset-gpios` low, and the node declares its supplies as always-on rails.
- Failure scenario: the driver probes secondary i2c addresses while the chip is still in reset. Today the display works, because the later retry (alt-mode event) succeeds, but this is probe-order dependent, and a kernel bump can turn it into a failed probe (no `card1-DP-1`). check-device.sh only asserts that the connector exists, and `journal-warn` does not flag it.
- Fix direction: do not hold reset low in `pinctrl-0` when the driver manages the GPIO, or add a `regulator-always-on`/power-up delay as ChromeOS does. Add a check that `dmesg` has no `anx7625_reg_write` errors after settle.

## Reviewed and found fine (no finding)
- `kernels/mediatek-mt81/patches/series` lists exactly the 10 patch files; `validate-devices.sh` and the 30 tests pass.
- kukui symlinks resolve against the installed `alsa-ucm-conf` (`conf.d/mt8183_da7219_m/mt8183_da7219_m.conf` to `../../MediaTek/mt8183/mt8183_da7219_rt1015p/...`; `nvm_00440302_i2s.bin` to `..._eu.bin`, same dir).
- Permissions: the three `files/usr/local/{bin,sbin}` scripts and all `check-device.sh` are 0755.
- Live `lru_gen=0x0003`, schedutil, kyber and IRQ routing match the repo intent. The unit symlink and udev rule are installed and byte-identical to the repo.
- Package self-Provides/Conflicts of `hayato-device` is legal in dpkg, and board-to-board swaps work through Replaces.

handoff: HI/EF - `desktop/uis/sway/files/etc/sway/config.d/23-hayato-screensaver.conf:68,69,72,73` hardcodes `/home/brunux/.config/bin/{hayato-screensaver,sway-lock,night-light}` (violates the "no hardcoded home paths" rule; this one is in desktop, outside devices/).
handoff: HI - `desktop/.../doc/hayato/04-software.md:443` and `06-troubleshooting.md:216` point at `~/.config/bin/hayato-dp-resume`, but the board deb installs `/usr/local/bin/hayato-dp-resume`.
handoff: G - hayato-dp-resume requires `sudo -n` (passwordless sudo for the default user); confirm that is an intended security posture.
handoff: A core - the device deb has no Depends/conffiles (B-009/B-010); `core/scripts/build-rootfs.sh:91-95` copies `devices/<board>/files` into the rootfs AND the deb installs the same files; check for double ownership at image build.

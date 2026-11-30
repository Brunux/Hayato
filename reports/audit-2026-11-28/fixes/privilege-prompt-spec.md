# Spec: one shared admin password prompt (installed systems need a password for sudo)

Status: design (UI/UX Design Gate, desktop/AGENTS.md invariant 0). No code in this document.
Owner decision (REPORT.md, round 2): installed systems need a password for sudo. The live image
keeps NOPASSWD (`/etc/sudoers.d/90-hayato-live`). Suspend, hibernate, reboot (and poweroff, see Q1)
use plain `systemctl`/`loginctl`. Every other privileged action tries `sudo -n` first, then shows
ONE shared in-window prompt and caches through sudo's own timestamp.

## 0. Key mechanism decision: prime the timestamp, do not feed the command

The gate never sends the password to the target command. It runs `sudo -S -p '' -v` once with the
password on stdin. This refreshes sudo's timestamp for the window's terminal. The original command
then runs unchanged as `sudo -n …`. This works because Task children (`hayato-ui/src/task.rs:186`
`spawn_child`) and blocking `Command`s inherit the window's controlling tty and session, and sudo's
default `timestamp_type=tty` keys the timestamp to that tty and session. As a result:
- every existing argv (TaskView steps, `step::Step::root`, shell strings) keeps `sudo -n`. A
  timestamp that expires during a long task fails with a message instead of hanging;
- the password exists in one place only: the gate's stdin pipe to one short-lived `sudo -v`;
- a new `foot` window (new pty) asks again. That is expected and the manual documents it.

## 1. Call-site classification (desktop @ current pin; `hayato-cli/src` unless noted)

Classes: **(a)** no sudo needed (logind/polkit, or the unprivileged attempt is enough): remove
sudo. **(b)** interactive: goes through the gate. **(c)** background or probe: never prompts,
degrades to "needs admin". **(d)** headless or new terminal: the terminal's own sudo, or a clear error.
`n/a` = the string "sudo" is not a call (a dependency list or a guard).

| file:line | what runs / how | class |
|---|---|---|
| menu/mod.rs:269 | `sudo -n systemctl hibernate` (session action, blocking) | a → `systemctl hibernate` |
| menu/mod.rs:273 | reboot fallback row | a (delete row) |
| menu/mod.rs:277 | poweroff fallback row | a (delete row, Q1) |
| installer/ui.rs:3200, menu/mod.rs:552,570 | tests mirroring the rows | a (update asserts) |
| settings.rs:1883 | `nmcli radio wifi` fallback (NM polkit allows the active session) | a (drop fallback) |
| settings.rs:1894 | `bluetoothctl power` fallback | a (drop fallback) |
| system/vpn.rs:405 | `nmcli_run` fallback (already returns the first error) | a (drop fallback) |
| uis/…/bin/sway-suspend:42,50 | `sudo -n loginctl suspend`, `sudo -n sh -c 'echo mem…'` | a (keep `loginctl suspend`; drop the sudo tiers) |
| uis/…/bin/sway-hibernate:158 | `sudo -n systemctl hibernate` | a → `systemctl hibernate` |
| uis/…/config.d/22-sleep.conf:5 | comment describing the sudo fallback | a (fix comment) |
| system/setup/probes.rs:163 | `sudo -n ufw status` (setup snapshot probe) | c (read `/etc/ufw/ufw.conf` like settings.rs:528) |
| system/settings.rs:535 | `sudo -n ufw status` fallback after ufw.conf | c (keep `-n`; `None` → "unknown (needs admin)") |
| system/about.rs:353 | `sudo -n journalctl -p err` count (facts load) | c (plain journalctl; label "needs admin" if empty + denied) |
| system/about.rs:575 | Errors fact → log viewer | c (already falls back; add the note line) |
| system/vpn.rs:246 | `wg show endpoints` fallback (live poll) | c (keep `-n`; endpoint shows "needs admin") |
| system/dns.rs:575 | `sudo_available()` = `sudo -n true` | c → `privileged::probe()`; never prompts |
| uis/…/bin/hayato-profile:970,986 | journal/dmesg into the export bundle | c (keep `-n`; write "skipped: needs admin") |
| system/about.rs:65 | `foot -e sudo -n journalctl` popup (new pty) | d (drop `-n`: the popup's own sudo asks) |
| hayato-mcp/src/manifest.rs:644 | test: no MCP tool maps to sudo | d (keep; MCP never reaches the gate) |
| system/mod.rs:215 | `sudo()` helper = `sudo -n` + argv | becomes `privileged::run_cached` |
| system/pkg_guard.rs:212 | `install_argv` builder (software, pkg, bundles, vpn) | b (callers gate) |
| system/pkg.rs:549,571,591,597 | remove / update / full-upgrade → TaskView | b |
| system/software/mod.rs:1251,1262 | remove / only-upgrade → TaskView | b |
| system/format.rs:619,635 | partition + mkfs → TaskView | b |
| system/swap.rs:786,795,886,1024,1036 | swapoff/reload/adopt/create → TaskView | b |
| system/swap.rs:373 | `ensure_resume_none` (blocking, before the Task) | b (covered by same gate) |
| system/step.rs:47 | `Step::root` → `step::run` (blocking) | b (b in TUI, d headless) |
| system/fstab.rs:124,127 | install + mv `/etc/fstab` (blocking) | b |
| system/tz.rs:332,347 | `timedatectl set-timezone / set-ntp` | b (Q3) |
| system/locale.rs:54,58 | `localectl set-locale`, `locale-gen` | b (Q3) |
| system/hostname.rs:22,26 | `hostnamectl`, `sed -i /etc/hosts` | b (Q3) |
| system/dns.rs:517,527,529,539 | `nmcli connection modify/up` (system profile) | b |
| system/clean.rs:278,284,293,294 | `apt-get clean`, `journalctl --vacuum` (ActionRunner) | b (gate before `spawn`) |
| system/ssh.rs:373,377 | `systemctl enable/disable --now ssh` | b |
| system/settings.rs:2820 | battery charge limit write | b |
| system/settings.rs:2833,2837 | `ufw enable/disable` | b |
| system/settings.rs:2915 | `sudo -n chpasswd` (stdin) | b (Q4) |
| system/setup/backup.rs:51 | `toggle_ufw` | b |
| system/setup/mod.rs:1639 | backup-system.sh via `run_interactive_cmd` | b (gate, then shell) |
| system/setup/bundles.rs:170 | apt shell string via interactive cmd | b |
| system/vpn.rs:1066 | `nmcli -s … show` (read a profile's secrets to edit it) | b |
| system/vpn.rs:3196 | openvpn plugin install (interactive shell) | b |
| system/qr.rs:153 | `nmcli -s` Wi-Fi PSK for the QR | b |
| greeter/mod.rs:548 | `sudo -n install` greeter config | b |
| installer/ui.rs:633 | `sudo -n setsid systemd-inhibit … installer apply` | b (live: probe grants silently) |
| system/dev.rs:1754,1762,1769 | **plain `sudo`** (no `-n`) inside a Task: prompts over the frame (bug) | b (add `-n`, gate) |
| pkg_guard.rs:93; qr.rs:34; software/mod.rs:39; pkg.rs:1015; dev.rs:1529; about.rs:1058 | package name / `missing()` lists | n/a |

Counts: **a = 10 lines (7 Rust + 3 script) plus test asserts; b = 49 lines in 22 files; c = 8 (6 Rust + 2
script); d = 2; n/a = 6.** The task's list of 21 files is complete, plus ssh.rs, tz.rs, locale.rs,
hostname.rs, dns.rs, fstab.rs and clean.rs, which reach sudo through the `system::sudo` helper.

## 2. Shared mechanism: `hayato-cli/src/system/privileged.rs` (+ `PrivGate` UI in hayato-ui)

```rust
pub struct PrivRequest { pub action: String, pub reason: String, pub runs: Vec<String> } // runs = step labels
pub enum Access { Ready, NeedsPassword, NotAllowed, Headless }          // probe(), never prompts
pub enum Verdict { Granted, WrongPassword, Locked, NotAllowed, Failed(String) }
pub enum Outcome { Ran(String), NeedsAdmin, Denied(Denial), Failed(String) }
pub enum Denial { Cancelled, TooManyTries, Locked, NotAllowed }

pub fn probe() -> Access;                       // `sudo -n true`; Headless when no tty / MCP host
pub fn verify(secret: Secret) -> Verdict;       // `sudo -S -p '' -v`, password + "\n" on stdin, then EOF
pub fn run_cached(argv: &[&str]) -> Result<String, String>;   // today's `sudo -n` (old helper)
pub fn run(argv: &[&str], req: &PrivRequest) -> Outcome;      // headless/CLI entry (class d)
pub struct Secret(Vec<u8>);                     // Drop: write_volatile zeros + compiler_fence; no Debug/Clone
```

- **TUI flow:** the screen calls `probe()` on the UI thread (fast, `-n`). `Ready` runs the action.
  `NeedsPassword` opens `PrivGate::ask(req)`. `NotAllowed` opens the Denied card.
  `verify` runs on an `ActionRunner` thread. `Granted` resumes the pending action, which calls
  `run_cached` or starts its Task unchanged.
- **The secret:** `Input::take_secret(&mut self) -> Secret` moves the bytes out and zeroes the
  String buffer. A masked `Input` prints `Input(***)` for `Debug` and its `Clone` panics in debug
  builds. The verify `Command` gets `env_clear()` except `PATH` and `LC_ALL=C`, and removes
  `SUDO_ASKPASS`. Its argv is fixed (`sudo -S -p '' -v`, no `-A`). Its stderr is read into memory
  and classified, never written to a Task log, `state.log` or the frecency file. A masked Input
  never feeds filter, search or frecency. `HAYATO_DEBUG_STATE` logs only the variant name.
- **Classify stderr (LC_ALL=C):** "incorrect password" or "Sorry, try again" → WrongPassword.
  "account is locked", "Account locked" or "faillock" → Locked. "not in the sudoers file" or
  "may not run sudo" → NotAllowed. Anything else → Failed(last line). Fast path: if the user is in
  none of the `sudo`/`admin`/`wheel` groups (`getgroups`), return NotAllowed without asking.
- **Tries:** the gate keeps the count, not sudo. Each verify sends one line and then EOF, so sudo
  never re-prompts. After 3 WrongPassword verdicts the gate shows Denied(TooManyTries). PAM's delay
  of about 2 s happens off the UI thread.
- **Headless (`run`, class d):** with no hayato window but a stdin TTY (a plain shell), it execs
  `sudo` so the terminal asks in its own way. With no TTY, or under MCP, it prints the headless
  error and exits 77 (`EX_NOPERM`). MCP tools never map to privileged commands (manifest.rs:644).

## 3. Prompt UI: `PrivGate` replaces the host body (invariant 11)

One phase enum (invariant 12). The host screen adds one variant to its own enum, for example
`PkgStage::Privilege(PrivGate, Pending)`, and does not keep a bool beside it.
```rust
pub enum PrivPhase {
    Idle,
    Asking   { req: PrivRequest, input: Input /*masked*/, tries_left: u8, note: Option<&'static str> },
    Verifying{ req: PrivRequest, tries_left: u8 },            // ActionRunner in flight
    Denied   { req: PrivRequest, why: Denial },
    Granted  { req: PrivRequest },                            // transient: host resumes next tick
}
```
**Keys (no Alt):** Enter submits (an empty field does nothing). Esc → Denied(Cancelled) → back to
the host body with a banner. Ctrl+C returns `Outcome::Continue` so App closes the window (Navigation
§4). Ctrl+U clears and Ctrl+W deletes a word. Tab/BackTab moves between the field and the buttons,
←/→ choose a button, and Cancel is the default (as in `Confirm`). On a Denied card, Enter on
`[ Back ]` returns and `r` is "Try again" (TooManyTries only). **Pointer/touch:** the field and two
pills in an `ActionStrip`. `draw()` and `hit()` share one `layout(area, &Design)`. In tablet
density each pill is ≥3 rows × ≥12 cols. **Motion:** the field cursor uses `render_field(...,
focused, blink_on, ColorRole::Bg, ...)` and is solid when `reduced_motion`. The Verifying spinner is
essential progress, so it is exempt (invariant 20).
**Copy:** "Runs" lists the human step labels (`apt-get install --no-install-recommends vlc`), never
`DEBIAN_FRONTEND=…` or the `sudo` word. The header right-hand status is the state as a word.

80×24, normal density (the body is replaced, so no list text is visible):
```
 Hayato · Software                                         Admin password needed
╭─ Install vlc ────────────────────────────────────────────────────────────────╮
│ Installing software changes the system for every user.                       │
│                                                                              │
│ Runs  apt-get install --no-install-recommends vlc                            │
│                                                                              │
│ Password for <user>                                                          │
│▍••••••••█                                                                    │
│ Your login password. Hayato remembers it for a few minutes.                  │
│                                                                              │
│ That password is not right. 2 tries left.                (only after a miss) │
╰──────────────────────────────────────────────────────────────────────────────╯
                 ╭──────────╮  ╭────────────╮
                 │  Cancel  │  │  Continue  │
                 ╰──────────╯  ╰────────────╯
 Enter continue · Tab buttons · Ctrl+U clear · Esc cancel
```
80×24 tablet: the same order with double row spacing. Drop order when rows run out: the hint line,
then the blank lines, then "Runs" folds to `Runs  3 steps` (a tap expands it). The field, the
reason and the pills never drop.

152×45 (both densities; the card is centred, 96 wide, in a cleared body):
```
 Hayato · Format a disk                                                                                       Admin password needed
                         ╭─ Format /dev/sda as ext4 ────────────────────────────────────────────────────────────────╮
                         │ Formatting erases everything on this disk. It needs administrator rights.                │
                         │                                                                                          │
                         │ Runs   1  sgdisk --zap-all /dev/sda                                                      │
                         │        2  sgdisk -n 1:0:0 /dev/sda                                                       │
                         │        3  mkfs.ext4 -F /dev/sda1                                                         │
                         │                                                                                          │
                         │ Password for <user>                                                                      │
                         │▍••••••••••█                                                                              │
                         │ Your login password. Hayato remembers it for a few minutes, then asks again.             │
                         ╰──────────────────────────────────────────────────────────────────────────────────────────╯
                                                    ╭──────────╮   ╭────────────╮
                                                    │  Cancel  │   │  Continue  │
                                                    ╰──────────╯   ╰────────────╯
 Enter continue · Tab buttons · Ctrl+U clear · Esc cancel
```
Verifying: the field is read-only and the line under it shows `⠋ Checking password…`. Denied: the
same card in the outcome colour (amber for Cancelled, TooManyTries and Locked; red for NotAllowed).
The field is replaced by the message. The pills are `[ Back ]`, plus `[ Try again ]` for
TooManyTries only (invariant 19). The status word is always present (invariant 20).

## 4. Copy (exact strings)

| state | string |
|---|---|
| card title | `{action}` (the Task title, e.g. `Install vlc`), per invariant 18 |
| header status | `Admin password needed` / `Checking password…` / `Not allowed` / `Locked` |
| reason (caller) | one sentence that ends with a period, e.g. `Installing software changes the system for every user.` |
| field label | `Password for {user}` |
| field hint | `Your login password. Hayato remembers it for a few minutes, then asks again.` (80 cols: `…for a few minutes.`) |
| wrong password | `That password is not right. 2 tries left.` / `That password is not right. 1 try left.` |
| too many tries | `Three wrong passwords. Nothing was changed.` |
| lockout | `This account is locked after too many wrong passwords. Wait a few minutes, then try again. Nothing was changed.` |
| no sudo rights | `Your account cannot make system changes. Ask the owner of this computer to add you to the sudo group. Nothing was changed.` |
| cancelled (banner) | `Cancelled. Nothing was changed.` |
| other failure | `sudo refused: {last line}. Nothing was changed.` |
| class c label | `needs admin` (muted, beside the value: `Firewall  unknown · needs admin`) |
| headless (stderr) | `hayato: {action} needs administrator rights. Run it in a terminal, or: sudo hayato {args}` (exit 77) |

## 5. Witnesses

1. **Pure state machine** (`privileged.rs` `#[cfg(test)]` + `PrivGate`): a transition table for
   Asking→Verifying→{Granted, Asking(tries−1), Denied(TooManyTries) after 3, Denied(Locked),
   Denied(NotAllowed)}; Esc → Denied(Cancelled); Ctrl+C → `Outcome::Continue`; empty Enter → no-op.
   `classify()` fixtures use real LC_ALL=C sudo/faillock stderr lines.
2. **Snapshots** (`tests/screens.rs`): Asking and Denied(Locked) at 80×24 and 152×45, normal and
   tablet (8 renders). Assert no host list text (invariant 11), that the reason and `Runs` appear,
   that the field shows only `•`, and that the pills' hit rects are ≥3 rows in tablet density.
3. **Secret never leaks** (`tests/privileged.rs`): put a fake `sudo` script on `PATH` in a
   tempdir that records `"$@"`, `env` and stdin. Run `verify(Secret::from("hunter2-xyz"))`. Assert
   the marker is in the stdin record only, not in argv, env, the Task log dir, `state.log` or the
   frecency file. Also assert that `Secret` is zero after drop (`wipe` on a borrowed buffer) and
   that `format!("{:?}", masked_input)` has no marker.
4. **Guard test**: a test fails if `"sudo"` appears as an argv word in `hayato-cli/src` outside
   `privileged.rs` and the allowlisted builders in this table, or if `"-S"` appears outside
   `privileged.rs`. New raw call sites cannot land.
5. **check-desktop.sh**, new `section "Admin rights"`: `sway-suspend` and `sway-hibernate` contain
   no `sudo`; no `sudo ` without `-n` inside hayato `Task` argv (static grep); a runtime info line
   reports `sudo -n true` as `cached/NOPASSWD` or `password required`; `hayato … --print` paths
   exit 77 with the headless string when run with `</dev/null` and no tty.
6. **Manual**: a new section `## Administrator password` in
   `uis/sway/files/usr/share/doc/hayato/05-system.md` (what asks, why once per window, the
   ~15 min cache, what "needs admin" means, lockout recovery via `faillock --reset` from a root
   shell). Fix `01-welcome.md:40` ("sudo does not ask for a password" is now true only on the live
   image) and `05-system.md:469,475` (the reboot chain).
7. **AGENTS.md (desktop), invariant 24, the text:**
   > **24. Root goes through one gate.** Installed systems need a password for sudo; the live image
   > does not. Suspend, hibernate, reboot and poweroff use logind (`systemctl`/`loginctl`), never
   > sudo. Every other root action calls `system::privileged`: `probe()` (`sudo -n true`, never
   > prompts), then the shared `PrivGate` card that replaces the body, which primes sudo's
   > timestamp with `sudo -S -p '' -v`. The command itself then runs unchanged as `sudo -n`. The
   > password lives in a zeroed `Secret`, travels only over that one stdin pipe, and is never in
   > argv, env, logs, `state.log` or frecency. Probes and background polls never prompt; they show
   > `needs admin`. Headless runs exec the terminal's own `sudo` or exit 77. `tests/privileged.rs`
   > and the argv guard enforce this.

## 6. Priorities and order (one PR in `hayato-desktop`, then a pin bump)

- **P0** (an installed system is broken without it): `privileged.rs` + `Secret` + `Input::take_secret`
  and Debug redaction; `PrivGate` widget + phase; class (a) edits (menu rows, sway-suspend,
  sway-hibernate, 22-sleep.conf); every class (b) site, including the dev.rs plain-`sudo` bug;
  witnesses 1–4; the 01-welcome.md fix.
- **P1**: class (c) "needs admin" labels; about.rs:65 terminal sudo; headless `run` + exit 77;
  check-desktop section; the 05-system.md section; the AGENTS.md rule.
- **P2**: a polkit rule letting the `sudo` group set hostname, timezone and locale without a
  prompt (Q3); Settings → "Forget admin password now" (`sudo -k`); Q2 cache scope.

Order:
1. `privileged.rs` (probe, verify, classify, Secret, run_cached) + unit tests + leak test.
2. `PrivGate` in hayato-ui + snapshots.
3. Rename `system::sudo` → `privileged::run_cached`.
4. Class (a) deletions and scripts.
5. Class (b) TaskView sites (pkg, software, format, swap, dev, installer).
6. Blocking and ActionRunner sites (settings, tz, locale, hostname, dns, fstab, clean, ssh, qr,
   vpn, greeter).
7. Interactive-shell sites (setup backup and bundles, vpn openvpn).
8. Class (c) and (d).
9. Guard test, check-desktop, manual, AGENTS.md.
10. Umbrella: bump the pin, `./build.sh validate`.
The core repo change (remove `99-$USERNAME` NOPASSWD in `rootfs-setup.sh:165` from installed
targets; keep `90-hayato-live`) lands in `hayato-core` in the same release.

## 7. Owner questions

- **Q1.** Should poweroff join suspend, hibernate and reboot as plain `systemctl`? Recommendation:
  yes, because logind allows it for the active session.
- **Q2.** Cache scope: keep sudo's default per-terminal timestamp (each new window asks once), or
  ship `Defaults timestamp_type=global`? Recommendation: keep the per-terminal default.
- **Q3.** There is no polkit agent in the Sway session, so `hostnamectl`, `timedatectl` and
  `localectl` keep sudo plus the prompt. Alternatively, ship a polkit rule for the sudo group (P2).
- **Q4.** For the password change (settings.rs:2915), keep `sudo chpasswd` behind the gate, or
  switch to `passwd`, which checks the current password itself?

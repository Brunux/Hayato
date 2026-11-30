# Lane G - Security and privacy (read-only audit, 2026-11-28)

Scope read: desktop/rust/crates/hayato-cli/src/system/{connect,share}/, hayato-mcp + cli/mcp.rs, greeter, installer/identity.rs,
hayato-music-core/spotify.rs, polkit rules, systemd units, udev helpers, core/scripts/rootfs-setup.sh + lib-dist.sh.
Live checks: `ss -tulpn` (only 127.0.0.1 listeners for opencode/claude; no Hayato listener while idle), perms in ~/.config/hayato,
`systemd-analyze security hayato-irq-balance.service` (8.1 EXPOSED), `/etc/sudoers.d/99-brunux`, setuid list (stock Debian only), `ssh` is disabled.
Checked and found sound (no finding): constant-time token compare, 128-bit /dev/urandom tokens, `sanitize_filename` (basename + ASCII allowlist),
HTML escaping on Share pages, trust.rs 0600 create-with-mode + 0700 dir, identity key 0600, MCP call log 0600, MCP screenshot dir 0700,
WS Origin check, one-time pair_token rotation + nonce replay set, KDE payload TLS fp pinning, greeter polkit rule (local+active+_greetd only), setuid set.

### G-001 Unauthenticated LAN host can unpair or kick a trusted KDE device
- Severity: P1
- Confidence: confirmed
- Where: desktop/rust/crates/hayato-cli/src/system/connect/kdeconnect.rs:777-785 (unpair), :677-686 (session insert), :756-757 (session remove), :709-713
- Evidence: `kdeconnect.pair` with `pair:false` calls `trust.unpair(peer_id)` BEFORE any check that the TLS peer cert matches the stored `cert_fp`; `peer_id` comes from the plain-text identity packet (self-asserted `deviceId`, broadcast on UDP 1716). The session map is keyed by that same unauthenticated id, inserted before trust is checked and removed on exit.
- Failure scenario: any host on the LAN learns a paired phone's deviceId from its UDP identity broadcast, connects claiming that id, sends `pair:false`; the phone is silently deleted from devices.json. Even without that, its connection ending removes the legitimate session entry and the real phone's loop exits.
- Fix direction: gate `unpair` and session replacement on `verify_kde(peer_id, peer_cert_fp)`; key sessions by (id, fp). Add a unit test with a wrong-fp peer.
- Verdict: CONFIRMED — kdeconnect.rs:777-781 unpairs on self-asserted deviceId before any verify_kde; session insert (:677) precedes trust check and keyed by id only; exposure limited to while the Connect window is open (10c), still P1.

### G-002 KDE pairing prompt can be spammed and the single pending slot held
- Severity: P2
- Confidence: likely
- Where: kdeconnect.rs:817-860 (`pending_auth` single slot, 60 s); connect/server.rs:1170-1190
- Evidence: any unpaired LAN peer that completes the TLS handshake and sends `pair:true` raises an AuthRequested modal on the desktop and occupies the global slot for 60 s; further requests are denied. No per-IP rate limit or cool-down.
- Failure scenario: an attacker loops pair requests: the user sees repeated approve prompts (approval-fatigue, mis-click risk) and a real phone cannot pair.
- Fix direction: per-IP/id back-off, cap prompts per window, show the SAS prominently. Add rule to desktop/AGENTS.md 10c.

### G-003 Per-device capability switches exist but are never enforced; KDE peers get input and runcommand
- Severity: P2 (verifier: changed from P1)
- Confidence: confirmed
- Where: connect/trust.rs:14-40 (DeviceCapabilities), grep shows the only other use is screen.rs:264 (`Default::default()`); kdeconnect.rs:1048-1061 (mousepad/presenter), :1062-1072 (runcommand: lock, suspend, screenshot), :1288-1305 (wtype keystrokes)
- Evidence: no code path reads `capabilities.files/clipboard/notifications/folder_sync/...`. AGENTS 10c/trust.rs header advertise "per-device capability controls".
- Failure scenario: a user who revokes "clipboard" or "files" for a phone still has it honored; a paired KDE phone can type keys into the focused terminal (wtype) and move the cursor, i.e. remote keystroke injection into whatever is focused, with no capability gate or visible indicator.
- Fix direction: enforce capabilities in each handler (and add input/runcommand capabilities, default off for input); add an executable witness in check-desktop.sh. Update 10c.
- Verdict: PLAUSIBLE — severity P1->P2: capabilities are indeed never read, but no UI exists to revoke them (only trust.rs/screen.rs defaults), and touchpad/keyboard/runcommand are documented KDE features (02-menus.md:28) reachable only after user-approved cert-pinned pairing (kdeconnect.rs:864-872); real gap is the misleading 'capability controls' claim in trust.rs/10c.

### G-004 SAS pairing gives no MITM protection: fingerprint "pinning" is checked against a value the server itself supplies
- Severity: P1
- Confidence: likely
- Where: connect/server.rs:2148 (`const FP='{safe_fp}'` embedded by the server), :2155-2162 (`hashFp` vs `FP`), :2161 (`localSas` uses `FP`, not the URL fragment), crypto.rs:124 (`derive_sas`)
- Evidence: the browser cannot read the TLS leaf cert, so it compares `#fp=` from the QR to an FP string inside HTML delivered over the same (self-signed, click-through) connection, and computes the SAS from that same server-supplied `FP`.
- Failure scenario: an active LAN MITM that relays the page and WS (user clicks through the cert warning) serves its own JS/FP, forwards the pair_token to the real desktop and displays the same SAS the desktop shows; the user compares equal codes and approves, handing the MITM the long-term device secret.
- Fix direction: derive the SAS from the real TLS channel (RFC 5705 exporter / cert fp the desktop computes) or use the QR-carried fp inside a signed/hashed channel binding; at minimum document that the QR token (not the SAS) is the security boundary and shorten pair_token life. Rule for 10c: "SAS must be computed from material the page cannot choose".
- Verdict: CONFIRMED — the page computes SAS from the server-embedded FP (server.rs:2148,2161) and the desktop from its own spki_fp + MITM-chosen nonce (:1164); an active MITM serving its own page can show the desktop's SAS, so SAS adds no MITM resistance; requires active LAN MITM at pairing time plus the usual self-signed click-through.

### G-005 SAS is grindable: both nonces are attacker-chosen, no commitment, 20 bits
- Severity: P2
- Confidence: suspect
- Where: connect/crypto.rs:124-129; server.rs:1139-1164 (peer_nonce >= 8 chars, any value; session "nonce" is the pair token)
- Evidence: 6 digits (10^6 values) from SHA-256(fp, token, peer_nonce) where the phone side picks `peer_nonce` freely.
- Failure scenario: a MITM that knows the token (see G-004) tries ~10^6 nonces offline until the SAS its two legs show are equal; trivial compute.
- Fix direction: commit-then-reveal nonces (hash commitment first) or a longer SAS (8+ digits / words).

### G-006 Share/Connect uploads: no aggregate quota or connection cap; thread per socket (disk fill / DoS)
- Severity: P2 (verifier: changed from P1)
- Confidence: likely
- Where: share/server.rs:34-35,119-141 (unbounded `thread::spawn` per accept), :960-1010 (`POST /upload`, 512 MiB per request, any session kind); connect/server.rs:40,1386-1450,1512-1560
- Evidence: each request may write up to 512 MiB into ~/Downloads (or sync_root); nothing checks free space, total bytes per session, or concurrent requests; header read timeout is per-read (15-20 s) so slow clients pin threads.
- Failure scenario: anyone holding the Share URL (QR shown to a room, or sniffed from plain HTTP, see G-007) loops uploads until the eMMC/home fills, or opens many sockets; the device (small eMMC) stops booting a session cleanly.
- Fix direction: per-session byte budget + free-space check (`statvfs`) before accepting, cap concurrent handlers, total read deadline. Add to AGENTS 10b.
- Verdict: PLAUSIBLE — severity P1->P2: no quota/statvfs/handler cap confirmed (server.rs:24,121-141,934), but it needs the bearer token, the 5-min TTL bounds it, telemetry is visible in the TUI, and Connect uploads require a paired device; recoverable disk fill.

### G-007 Share session token travels in clear HTTP on all interfaces
- Severity: P2
- Confidence: confirmed (documented design, concrete exposure)
- Where: share/server.rs:100-111 (`TcpListener::bind("0.0.0.0:0")`, `http://{ip}:{port}/{token}/`); connect/server.rs:299 (bind 0.0.0.0)
- Evidence: token is the sole credential for download, upload and clipboard push; listener is not limited to the LAN interface chosen by `detect_lan_ip` (it also answers on VPN, hotspot/AP, Docker interfaces).
- Failure scenario: on shared Wi-Fi a passive sniffer reads the token from the first request and can fetch the shared file or push text to the desktop clipboard (see G-014) for the 5-minute life.
- Fix direction: bind to the detected LAN address only; offer HTTPS (reuse Connect identity) for Share when a second device is untrusted; shorten TTL after first successful transfer. Note the plain-HTTP decision explicitly in 10b.

### G-008 Folder-sync upload: symlink escape via final component or missing parent
- Severity: P2 (verifier: changed from P1)
- Confidence: likely
- Where: connect/sync.rs:83-124 (`safe_rel_path`, `must_exist=false` branch); connect/server.rs:1512-1545 (`create_dir_all` + `File::create`)
- Evidence: for uploads the code canonicalises only the PARENT and only `if parent.exists()`; the final path component is never checked (`File::create` follows a pre-existing symlink), and when the parent does not exist yet (nested path under a symlinked directory) the containment check is skipped entirely before `create_dir_all`.
- Failure scenario: a symlink inside the sync folder (e.g. `Notes/link -> ~/.config/...` created by the user or a synced tool) lets a paired phone overwrite files outside `sync_root` via `X-Rel-Path`; leading-dot components are rejected, but non-dot targets (scripts in ~/.config/bin, autostart entries via a dir link) are reachable.
- Fix direction: walk components with `symlink_metadata`, refuse any symlink, create with `O_NOFOLLOW|O_EXCL` to a temp name then `rename`; canonicalise the deepest existing ancestor. Unit tests for symlink file/dir cases.
- Verdict: CONFIRMED — severity P1->P2: safe_rel_path never checks the final component and skips containment when the parent is missing (sync.rs:114-121), then create_dir_all/File::create follow links (server.rs:1534-1537); requires an authenticated paired device AND a pre-existing symlink in sync_root, contradicting the 10c 'strictly inside sync_root' rule.

### G-009 Folder-sync upload truncates then deletes the user's existing file on a failed transfer
- Severity: P2 (verifier: changed from P1)
- Confidence: confirmed
- Where: connect/server.rs:1531-1560 (`File::create(&target)` then `fs::remove_file(&target)` on any read/write error)
- Evidence: the target is opened with truncate before the body is read; on a dropped connection the error branch removes it. No temp file, no atomic rename.
- Failure scenario: phone loses Wi-Fi mid-sync of `Notes/todo.md`: the desktop's only copy is truncated and then deleted (data loss, also reachable by a malicious paired client).
- Fix direction: write to `.name.part` in the same dir, fsync, rename on success; remove only the temp file.
- Verdict: CONFIRMED, duplicate of C-004 — same root cause (File::create truncate then remove_file on error, server.rs:1537-1550); severity aligned to C-004's verified P2 (data integrity, not a security boundary).

### G-010 LocalSend push uses `curl -k` and ignores the announced fingerprint
- Severity: P2 (verifier: changed from P1)
- Confidence: confirmed
- Where: share/localsend.rs:259-275, 303-320 (`-sk`), :64-90 (fingerprint parsed but never used for pinning)
- Evidence: peers are identified by alias from an unauthenticated UDP multicast announcement; TLS verification is disabled and the LocalSend certificate fingerprint is not compared.
- Failure scenario: any LAN host announces itself as "Bruno iPhone"; the user picks it from the list and the file/text goes to the attacker; a MITM on the real peer's IP also reads it.
- Fix direction: pin the peer cert SHA-256 to the announced `fingerprint` (openssl or `curl --pinnedpubkey`), show fingerprint/IP in the picker.
- Verdict: CONFIRMED — severity P1->P2: curl -sk and unused fingerprint confirmed (localsend.rs:259-275,303-320); alias spoofing is inherent to LocalSend multicast discovery (pinning to the announced fp would not stop it), and MITM needs an active LAN attacker during a user-initiated send.

### G-011 Device secret is accepted (and thus logged/leaked) in URL query strings
- Severity: P2
- Confidence: confirmed
- Where: connect/server.rs:891-895 (`/api/sync/download`), :903-906 (`/api/download/<id>`) via `query_param(query_str, "secret")`
- Evidence: the long-lived 64-hex device secret is read from `?device=&secret=`.
- Failure scenario: phone browser history, any proxy/log, or a Referer-bearing navigation holds a reusable credential that grants clipboard/upload/sync access.
- Fix direction: headers only, or short-lived per-download signed token. Remove query path.

### G-012 Spotify tokens: argv exposure and create-then-chmod
- Severity: P2 (verifier: changed from P1)
- Confidence: confirmed
- Where: hayato-music-core/src/spotify.rs:251-268 (`--data refresh_token=...` ), :277, :296-310 (`-H "Authorization: Bearer ..."`), :56-62 (`fs::write` then `set_permissions 0600`)
- Evidence: access and refresh tokens are passed as curl command-line arguments, readable from /proc/<pid>/cmdline by every local user for the request's duration; `save_token` writes with default umask (0644) and only afterwards narrows to 0600.
- Failure scenario: another local account (or a sandbox escape in a browser tab running as another uid) reads the refresh token from `ps`; or reads spotify.json in the window between write and chmod (and the file stays 0644 if an old 0644 file exists and chmod fails).
- Fix direction: feed headers/body via `curl --config -` / `-H @file` on stdin; create the file with `OpenOptions::mode(0o600)` + atomic rename. Rule: "no credential in argv" in desktop/AGENTS.md.
- Verdict: CONFIRMED — severity P1->P2: tokens in curl argv and write-then-chmod confirmed (spotify.rs:56-62,251-310), but live host is single-user (only uid brunux >=1000) and ptrace_scope=1; exposure is to other local uids only, and ~/.config/hayato is 0755 so the chmod race window is real but tiny.

### G-013 Spotify OAuth callback ignores `state`; `state` is a prefix of the PKCE verifier
- Severity: P2
- Confidence: confirmed
- Where: spotify.rs:107-112 (`state = &verifier[..16]`), :134-170 (callback loop never compares `state`)
- Evidence: the first request with a `code` (or `error`) on 127.0.0.1:8898 ends the login; the 16-char state leaks 16 of the 43 verifier characters in the authorize URL.
- Failure scenario: any local process/page that hits the callback first can abort the login (`error=`) or inject a code (exchange then fails thanks to PKCE, so impact is DoS/login CSRF only).
- Fix direction: independent random `state`, constant-time compare, ignore non-matching requests.

### G-014 Prompt-injection surfaces reach the agent without provenance marking
- Severity: P2 (verifier: changed from P1)
- Confidence: likely
- Where: hayato-cli/src/mcp.rs:474-499 (`clipboard_read`), :364-388 (`desktop_windows` titles), :501-539 (`task_list` results); phone-to-clipboard paths share/server.rs:1002-1030 (`POST /clip` -> wl-copy), connect/server.rs:1284-1290, kdeconnect.rs:925-947 (`on_clipboard`); phone notifications -> hayato-notify -> screenshots
- Evidence: untrusted text (anyone with a Share URL, a paired phone, web page titles, file names) lands in tool results verbatim; only `clipboard_read`'s description warns about privacy, none says "treat as data". `desktop_screenshot` returns pixels of whatever (including injected notification text) is on screen.
- Failure scenario: a web page title, a phone-pushed "clipboard" or a notification contains instructions; the agent (which also has a shell, see G-016) reads them through MCP and acts.
- Fix direction: wrap every MCP string result from external sources in an explicit `untrusted:` envelope, state it in tool descriptions, and add the rule to desktop/AGENTS.md (hayato-mcp). Consider disabling clipboard push into the system clipboard unless the user confirms (G-007 interplay).
- Verdict: PLAUSIBLE — severity P1->P2: untrusted text does reach tool results unmarked (clipboard_read description only warns about privacy), but an envelope is a soft mitigation; the actual consequence depends on the agent's permissions (G-016/G-017), which is where the P1 lives.

### G-015 MCP `view_open` denylist is partial; open + screenshot is a path to model-visible secrets
- Severity: P2 (verifier: changed from P1)
- Confidence: likely
- Where: hayato-cli/src/mcp.rs:660-690 (deny set `.ssh|.gnupg|shadow|gshadow`); screenshot at :315-362
- Evidence: the model can open any other user-readable file in a viewer (`~/.local/share/opencode/auth.json`, `~/.local/share/hayato/connect/identity.key`, `~/.config/hayato/connect/devices.json`, `~/.config/hayato/cassette/spotify.json`, browser profile files) and then call `desktop_screenshot`, whose PNG path it can read.
- Failure scenario: a prompt-injected or misbehaving agent exfiltrates API keys/tokens although the manifest claims "read/propose only, no secrets".
- Fix direction: allowlist (Documents, Downloads, Pictures, Videos, Music, Notes) instead of denylist; deny `.config/hayato/connect`, `.local/share/{opencode,hayato}`, `.config/opencode`, `.mozilla`, `.config/chromium`. Executable witness in check-desktop.sh.
- Verdict: PLAUSIBLE — severity P1->P2: denylist is partial (mcp.rs:675-683), but every shipped MCP client (opencode) already has its own file/bash tools as the same user, so open+screenshot adds no new read capability; defense-in-depth only.

### G-016 MCP "read/propose-only" is not a boundary: agent runs as the user with passwordless root and no permission config
- Severity: P1
- Confidence: likely
- Where: ~/.config/opencode/opencode.json (only an `mcp` stanza, no `permission` block); core/scripts/rootfs-setup.sh:165-166; desktop AGENTS.md hayato-mcp rule; mcp manifest REFUSED `run` ("your own shell session is your command line")
- Evidence: the REFUSED table says there is "no second exec surface" because the agent has its own shell; the shell is the user's with `%sudo NOPASSWD:ALL` (G-017). opencode's default tool permissions allow bash/edit without prompting.
- Failure scenario: any prompt injection (G-014) can run `sudo` commands, read every credential and flash disks without the Act/Propose gates ever being consulted.
- Fix direction: ship an `opencode.json` `permission` block (bash/edit = ask, webfetch = ask) in the image; state in AGENTS.md that MCP tiers are UX gates, not a sandbox, and add the permission block as a check-desktop.sh witness.
- Verdict: PLAUSIBLE — shipped desktop/uis/sway/files/home/.config/opencode/opencode.json has only an mcp stanza (confirmed live too); opencode's default-allow bash/edit was not verifiable offline; root cause of the root escalation is G-017; manifest 'no second exec surface' wording is a documented design choice.

### G-017 `%sudo ALL=(ALL) NOPASSWD:ALL` is written on every install, live and installed
- Severity: P1
- Confidence: confirmed
- Where: core/scripts/rootfs-setup.sh:165-166; desktop/rust/crates/hayato-cli/src/installer/identity.rs:318-325 (re-written on the installed target); live: /etc/sudoers.d/99-brunux
- Evidence: not recorded as a decision in AGENTS.md/core/AGENTS.md (grep NOPASSWD: no hits outside code); greeter config save and hayato menus rely on `sudo -n` (greeter/mod.rs:548).
- Failure scenario: any user-level compromise (browser, Connect/Share bug, phone-fed input, agent) is instantly root with no prompt, on a machine that stores a trust store, Wi-Fi PSKs and SSH keys.
- Fix direction: keep NOPASSWD for the live image only; installer writes a password-requiring sudoers (or a narrow command list for the few `sudo -n` helpers: greeter.toml install, systemctl ssh). If kept, record it as an explicit decision with threat model in core/AGENTS.md.
- Verdict: CONFIRMED — rootfs-setup.sh:165 and identity.rs:322-325 write %sudo NOPASSWD:ALL; live sudo -n true succeeds. Correction: it IS documented (05-system.md:220, docs/plan-installer.md:423, release notes), just not in core/AGENTS.md; documented decision with concrete consequence, stays P1.

### G-018 Published images ship `debian:debian` with passwordless sudo; SSH toggle never warns
- Severity: P1
- Confidence: confirmed
- Where: core/scripts/build-rootfs.sh:19, rootfs-setup.sh:8,161-162; desktop/rust/crates/hayato-cli/src/system/ssh.rs (no mention of password/default credentials; Enable row at :110)
- Evidence: `USERPASS=debian` is baked into the card images (installer replaces it only on the install path, UI validates non-empty at config.rs:160, but `mod.rs:140` headless `run_worker` takes an unvalidated JSON config and an empty password silently keeps `debian`, identity.rs:326). sshd is disabled by default (confirmed live), and PasswordAuthentication stays Debian default (yes).
- Failure scenario: user flashes the card image (no installer run), enables Settings -> SSH from the menu, and the machine accepts `debian`/`debian` with root via sudo from the LAN.
- Fix direction: force a first-boot password change (`chage -d 0` + greeter prompt) or refuse to enable ssh while the password hash matches `debian`; require non-empty password in headless mode. Add witness in check-core.sh; rule in core/AGENTS.md.
- Verdict: CONFIRMED — USERPASS=debian (build-rootfs.sh:19, rootfs-setup.sh:8), headless empty password keeps it (identity.rs:326 filter), ssh.rs has no warning; documented decision (05-system.md:214-225 warns + docs/plan-additions.md §10 chose 'off by default, on from Settings'), consequence remains on card images.

### G-019 Connect/Spotify/trust state is not in the release sanitizer lists
- Severity: P2 (verifier: changed from P1)
- Confidence: likely
- Where: core/scripts/lib-dist.sh:55-82 (DIST_EXCLUDES has no `/home/*/.config/hayato/connect/`, `/home/*/.local/share/hayato/connect/`, `/home/*/.config/hayato/cassette/spotify.json`, browser profiles)
- Evidence: grep for `hayato/connect|cassette|spotify|devices.json` in lib-dist.sh, make-release.sh, make-image.sh returns nothing; trust.rs, crypto.rs and spotify.rs store there.
- Failure scenario: a release built from a used build tree ships the maintainer's ECDSA identity key, paired-device list (secret hashes) and Spotify refresh token.
- Fix direction: add the paths to DIST_EXCLUDES and to `dist_assert_*`. handoff to lane A.
- Verdict: PLAUSIBLE — severity P1->P2: paths are absent from DIST_EXCLUDES/dist_sanitize (lib-dist.sh:45-127), but the build rootfs is a fresh debootstrap whose home only gains this state if Connect/Cassette is run inside it; still a gap against lib-dist.sh's own 'used tree' policy (it already covers opencode for that reason).

### G-020 Greeter runtime dir falls back to predictable /tmp path
- Severity: P2
- Confidence: suspect
- Where: hayato-cli/src/greeter/mod.rs:753-760, :717-735 (`create_dir_all` + `fs::write`), :906 (`sway -c <runtime>/sway.conf`)
- Evidence: if `XDG_RUNTIME_DIR` is empty for the `_greetd` session the greeter uses `/tmp/hayato-greeter-<pid>` with default perms, follows pre-existing dirs/symlinks, then executes sway with the config inside it.
- Failure scenario: a local unprivileged user pre-creates the directory for a predictable pid; the greeter writes/uses a sway.conf the attacker controls (sway `exec`), running code as `_greetd` and seeing the login password prompt.
- Fix direction: `mkdir` with 0700 + `O_EXCL`/`create_new`, verify ownership; refuse /tmp fallback (use /run/hayato-greeter owned by _greetd via tmpfiles.d). Same pattern in hayato-ui/recording.rs:39-47 (state dirs under /tmp).

### G-021 Root oneshot units are unsandboxed; automount mounts any USB filesystem even when the session is locked
- Severity: P2
- Confidence: confirmed
- Where: desktop/uis/sway/files/etc/systemd/system/hayato-automount@.service, hayato-display-hotplug.service (no hardening keys), devices/*/etc/systemd/system/hayato-irq-balance.service (partial; `systemd-analyze security` = 8.1 EXPOSED), udev rule 90-hayato-automount.rules, usr/local/sbin/hayato-automount
- Evidence: units run as root with full filesystem/network access; automount triggers on any `usb` block device with ID_FS_USAGE=filesystem and mounts via udisks as the user (the helper checks for plugdev membership, not screen lock). Device labels flow into notification text.
- Failure scenario: a hostile USB stick (crafted exFAT/ext4 image) is mounted automatically while the laptop is locked, exposing kernel filesystem parsers; label text is shown in a card.
- Fix direction: add `ProtectHome=`, `PrivateNetwork=`, `NoNewPrivileges`, `ProtectSystem=` where compatible; skip automount while the session is locked (`loginctl show-session -p LockedHint`); sanitize LABEL before notify. Rule in devices/AGENTS.md.

### G-022 `--url` and manifest payloads skip the http(s) scheme check before being put in an href
- Severity: P2
- Confidence: suspect
- Where: share/mod.rs:304-312 (`--url`), :258-266 (`--manifest`) versus the validated path :103-110; served at share/server.rs (`<a href='{safe_url}'>`)
- Evidence: `html_escape` prevents breaking out of the attribute but not a `javascript:` or `data:` URL value.
- Failure scenario: a script or piped data feeding `hayato share --url` hands a recipient's browser a `javascript:` link; one tap runs it in the Share origin (which also holds the upload/clip token in the page).
- Fix direction: apply the same scheme allowlist in `SharePayload::Url` construction for all sources.

### G-023 Share ZIP bundling follows symlinks and passes user paths without `--`
- Severity: P2
- Confidence: suspect
- Where: share/server.rs:356-380 (`zip -r -q <out> <paths...>`)
- Evidence: `zip -r` stores link targets by default and no `-y`; path arguments are not separated by `--`.
- Failure scenario: sharing a project folder containing a symlink to `~/.ssh` or `~/.config/...` bundles those files to the phone; a file literally named `-x...` is parsed as an option.
- Fix direction: add `-y` (store links) and `--`; or build the archive with the `zip` crate refusing symlinks.

### G-024 Connect TLS accept loop: unbounded threads and per-read timeouts
- Severity: P2
- Confidence: suspect
- Where: connect/server.rs:763-800 (byte-at-a-time header read, 20 s per read), accept loop spawning one thread per TLS connection; kdeconnect.rs:571-640
- Evidence: no cap on concurrent connections, no overall header deadline; the server is reachable on 0.0.0.0 and unauthenticated until WS hello.
- Failure scenario: a LAN host opens thousands of slow connections; the Connect window (and KDE loop) exhausts threads/fds on a 4 GB device.
- Fix direction: semaphore on handlers, total request deadline, drop idle pre-auth sockets after a few seconds.

### G-025 KDE `receive_kde_payload` and Connect receive write straight into ~/Downloads with default perms
- Severity: P2
- Confidence: confirmed
- Where: share/server.rs:create_unique_file (OpenOptions without `.mode()`), used by kdeconnect.rs:1375, connect/server.rs:1395, share/server.rs:968
- Evidence: files are created with umask-derived mode (0644; on a host with ~ 0755, like the live system, world-readable).
- Failure scenario: a private document pushed from the phone is readable by other local accounts (and by services that traverse ~).
- Fix direction: create with 0600 (user can relax), consistent with the 0600 policy elsewhere.

## Handoffs
handoff: A core - G-019 add Connect identity/trust store, cassette/spotify.json and browser profile paths to DIST_EXCLUDES + final-image grep; G-017/G-018 sudoers NOPASSWD and `debian` default password handling in rootfs-setup.sh, build-rootfs.sh
handoff: B devices - G-021 irq-balance and automount/hotplug units lack hardening; add devices/AGENTS.md rule for unit sandboxing
handoff: C rust - G-001, G-008, G-009 are code-level bugs in connect/{kdeconnect,sync,server}.rs with missing unit tests (wrong-fp peer, symlink upload, interrupted upload)
handoff: D leaks/runtime - G-012 tokens in argv (/proc/PID/cmdline), G-020 /tmp fallbacks, G-024 unbounded handler threads
handoff: EF ui-ux+navigation - G-002/G-004 pairing prompt must show SAS prominently with a deny-first default and a cool-down after repeated requests; G-018 first-boot password change flow
handoff: HI session/perf/DX/docs - G-016 add opencode `permission` defaults and AGENTS note that MCP tiers are not a sandbox; G-003 docs claim capability controls (10c, user manual) that are not enforced

# Fixlog: desk-connect (R6 + R13)

Worktree `/home/brunux/Dev/Hayato/.worktrees/desk-connect`, branch `fix/audit-desk-connect` (hayato-desktop).

| ID | Status | Commit | Note |
|---|---|---|---|
| G-001 | fixed | 90fb691 | KDE `pair:false` unpairs only from the pinned cert (`peer_may_unpair`); a trusted session slot can't be taken or removed by another cert claiming the same deviceId (`may_take_session` + per-connection serial). Unit test with a wrong-fp peer. |
| G-002 | fixed | 0db382c, 90fb691 | `trust::PairThrottle`: per-IP back-off (10 s doubling to 5 min) after a denied or expired prompt, for both web and KDE pairing. The SAS was already in the prompt. No UI change. |
| G-004 | partial | 0db382c, 90fb691 | SAS = H(server fp, client fp, token, server nonce, peer nonce). The desktop no longer sends its code. The page uses the QR `#fp=`, not the served FP. Residual: a browser can't read its TLS cert, so a MITM that serves its own page after a cert click-through still wins. needs-decision: accept "QR token is the boundary" (now documented, plus a 10-min token TTL), or invest in a native client / WebTransport `serverCertificateHashes`? |
| G-005 | fixed | 0db382c, 90fb691 | Commit-then-reveal: `hello{peer_commit}` -> `challenge{server_nonce}` -> `reveal{peer_nonce}`; grinding is no longer possible. Visible UX unchanged (6 digits on both screens). |
| G-006 | fixed | e4d44db, 90fb691 | `upload_admission`: 512 MiB per file, 2 GiB per session, statvfs keeps 256 MiB free; 32-handler cap (`ConnSlot`); 10 s head deadline. Applies to Share and Connect. |
| G-007 | partial | e4d44db, 90fb691 | Share and Connect TLS bind the detected LAN address (fallback 0.0.0.0 only if that bind fails). Share stays plain HTTP (recorded in 10b). needs-decision: HTTPS for Share, or a shorter TTL after the first transfer? |
| G-008 | fixed | c3f4dc0 | `safe_rel_path` walks each component with `symlink_metadata` and refuses any link, directory target or file parent. Checked again after `create_dir_all`. Symlink unit tests added. |
| C-004/G-009 | fixed | c3f4dc0, 90fb691 | `sync::receive_into`: O_EXCL 0600 temp beside the target, fsync, rename. A failure removes only the temp. Sync upload now needs a Content-Length (411 otherwise). Interrupted-body test added. |
| G-010 | partial | 81dc61f | An https LocalSend peer must present a cert whose SHA-256 equals the announced fingerprint; curl then pins the SPKI (`--pinnedpubkey`); URLs and tokens go through `curl -K -`. Alias spoofing is inherent to multicast discovery. needs-decision: show fp/IP in the picker (UI). |
| G-011 | fixed | 90fb691 | The secret is no longer read from query strings. `POST /api/ticket` (header auth) mints a single-use 60 s ticket for `/api/download/<id>` and `/api/sync/download`; web app JS updated. |
| G-012 | fixed | e0b67ca | Spotify curl calls take URL, Authorization and body from stdin config (`curl_with_config`). `spotify.json` is written 0600 to a temp file and renamed. |
| G-013 | fixed | e0b67ca | Random 128-bit `state`, independent of the verifier; the callback ignores requests without the matching state (constant-time compare). Applies to both the Web API and the streaming (connect.rs) logins. |
| G-022 | fixed | e4d44db | `prepare_serve_kind` applies `is_safe_http_url` to every URL source; anything else is served as text. |
| G-023 | fixed | e4d44db | `zip -r -q -y <out> -- <paths>` (verified locally with zip 3.0: the link is stored and `-x` stays a path). |
| G-024 | fixed | e4d44db, 90fb691 | Handler cap on the Share, Connect TLS and KDE accept loops. Read deadline before the TLS handshake; the request head must arrive within 10 s. |
| G-025 | fixed | e4d44db | `create_unique_file` creates files 0600 (Share, Connect and KDE receive). |
| D-006 | fixed | 90fb691 | `remove_runtime_marker` deletes `session.json` and its empty `hayato-connect` dir on Drop. Unit test added. |

Not in this package: G-003 (capability enforcement). AGENTS.md 10c now says capabilities are stored but not enforced. Cassette receiver lifecycle was left alone.

Docs: AGENTS.md 10b/10c (fd0ed3e); manual `02-menus.md` gets a new "Phones: Share and Connect" section and `09-music.md` gets a note on token handling.

## Commands run
- `zip -r -q -y out.zip -- d -x` in scratch: rc=0, symlink stored as a link, `-x` archived as a file (PASS).
- `which cargo rustc rustfmt`: none on the host. **No Rust was compiled, tested, linted or formatted locally.**
- No shell or Python scripts touched, so nothing to run for `bash -n` or unittest.

## CI must verify
- `cargo fmt --all -- --check`. rustfmt isn't on the host, so formatting was done by hand; run `cargo fmt` if CI flags it.
- `cargo clippy --workspace --all-targets -D warnings` and `cargo test --workspace`. Riskiest spots:
  - connect/server.rs: new WS protocol (`Challenge` / unit `AwaitingApproval` / `Reveal`), `run_pairing_gate`, ticket helpers, web app JS inside the big `format!` (brace doubling, new `client_fp` named arg), rewritten pairing test (`tls_ws` helper connects to `srv.ip`, because the listener now binds the LAN IP).
  - kdeconnect.rs: `(sessions.lock(), trust.lock())` tuple match (lock order sessions->trust, same as `broadcast_kde_packet`).
  - share/server.rs: `libc::statvfs` casts, `ConnSlot`.
  - localsend.rs: `SslConnector::configure()` / `set_use_server_name_indication`.
  - hayato-music-core: connect.rs imports trimmed (`Read`/`Write`/`Duration`/`SystemTime` removed); check for unused or missing imports.
- Manual check on a phone: web pairing shows the same 6 digits on both screens; Download/Pull buttons work through `/api/ticket`.

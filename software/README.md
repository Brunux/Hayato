# Software

Evaluated terminal software for Hayato OS, grouped by category — a reference list for future image updates rather than the shipped package manifest.

> [!NOTE]
> Nothing in this directory is wired directly into `core/packages/*.list` or `desktop/uis/sway/packages.list`. A few tools marked as candidates in older category notes already ship in Hayato OS `0.8.0` (including `fzf`, `tmux`, `lazygit`, `glow`, `mpv`, and `bluez`/`bluetoothctl`). See the [Software manual chapter](../desktop/uis/sway/files/usr/share/doc/hayato/04-software.md) for what the live image installs by default.

## At a Glance

Every category file uses the same four-column table derived from Debian forky arm64 archive metadata (`docs/screenshots/hayato-r1-sway.png` seeded the initial list):

| Column | Meaning |
|---|---|
| **Tool** | Upstream command name as invoked |
| **What it is** | One-line summary |
| **Package** | Debian binary package in forky arm64, `image` if preinstalled, or `—` when unpackaged |
| **Size** | Package `Installed-Size` from Debian forky arm64 (excludes dependency closure) |

When **Package** is `—`, parenthesized names indicate the closest **packaged alternatives** available from Debian APT today. Sizes drift between archive updates; re-check before adding a package to a manifest.

## Packaging Rules for `—` Entries

There are two supported paths for unpackaged tools, and one that is disallowed:

1. **Packaged source build** — Follow the pattern in `desktop/compositors/swayfx/`: pinned upstream version, `SHA256SUMS`, reproducible build script, and a signed `.deb`. Rust and Go tools are typical candidates.
2. **Use the packaged alternative** — Install the Debian-packaged equivalent listed in the row (default choice).
3. **No unverified static binaries** — Downloading prebuilt binaries from release pages has no provenance, update path, or architecture guarantee, and violates the repository distribution rules in `core/scripts/lib-dist.sh`.

## Categories

| File | Covers |
|---|---|
| [comms.md](comms.md) | Mail TUIs and IMAP synchronization |
| [development.md](development.md) | Editors, git, databases, documents, hex viewers, and HTTP/API tools |
| [games.md](games.md) | Offline terminal games |
| [media.md](media.md) | Video, local music, podcasts, and Spotify clients |
| [office.md](office.md) | Documents, spreadsheets, slides, and structured data explorers |
| [ops.md](ops.md) | Disk usage, kernel inspection, network diagnostics, and firewall tools |
| [utilities.md](utilities.md) | File managers, multiplexers, fuzzy finders, dashboards, Bluetooth, and transfers |

## Related Documentation

- [Software & package safety](../desktop/uis/sway/files/usr/share/doc/hayato/04-software.md) — what ships in the image, `hayato-apt`, and `pkg_guard`
- [Troubleshooting](../desktop/uis/sway/files/usr/share/doc/hayato/06-troubleshooting.md) — diagnosing missing packages, APT blocks, and runtime errors
- [Games](../desktop/uis/sway/files/usr/share/doc/hayato/08-games.md) — RetroArch, native HTML games, and `hayato-steam`

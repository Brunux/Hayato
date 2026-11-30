D-010 | fixed | 81c1495 | sway config/config.d use $HOME; 41 .desktop Exec use `sh -c 'exec "$HOME/.config/bin/X"'` (view keeps "$@" %U); lazygit Path= dropped; waybar comment fixed
HI-029 | fixed | 81c1495 | no /home/<user> left outside docs; check-desktop.sh gate added (literal scan + single `set $mod`); AGENTS rule added. glow.yml uses `~` (glow expands it, unverified on device); swaylock `image=` removed (sway-lock passes -i); 35-theme.conf `~`; make-theme.sh renders with home='~'
HI-018 | fixed | 81c1495 | night-light: lat/lon conf override, else TZ via zone.tab/zone1970.tab, else -S 07:00 -s 19:00; `where` subcommand; manual 04 + AGENTS table updated; check probe added
HI-011 | fixed | 81c1495 | welcome card (bash script, not Rust) and sway README now Alt+/
EF-001 | fixed | 81c1495 | same as HI-011
HI-012 | fixed | 81c1495 | 07-agents.md and check now Alt+minus / Alt+Shift+minus (config is source of truth); README `Alt+grave` scratchpad corrected
EF-002 | fixed | 81c1495 | same as HI-012
EF-020 | partial | 81c1495 | Mod4 default removed, comments fixed, single `set $mod` enforced by check; the glob still re-reads 00-logo-key.conf (idempotent) because keys.rs maps that path to "Keyboard" and is Rust
EF-021 | skipped | - | keyd comments live in devices/; desktop side has no stale mention
B-013 | fixed | 81c1495 | doc half: 04-software.md and 06-troubleshooting.md point at /usr/local/bin/hayato-dp-resume

Notes: Settings (Rust) rewrites night-light.conf; if it rewrites the whole file, user `lat=`/`lon=` are lost (CI/other package to check). build-hayato.sh sed of /home/brunux kept (harmless legacy rewrite).

Commands: bash -n check-desktop.sh make-theme.sh OK; sh -n night-light OK; manual `night-light where` for Madrid/Tokyo/Mexico City/unknown/override/bad lat OK; python3 -m unittest scripts/tests 21 OK. check-desktop.sh not run (needs a session).
CI must verify: sway accepts `$HOME` in bindsym exec/bindswitch; .desktop single-quoted `sh -c` launches (desktop-file-validate); glow `~` style path; no Rust changed.
- D-010 follow-up (orchestrator) | fixed | 6f945cb | .desktop Exec now bare PATH names; all entries pass desktop-file-validate; new installed-entry probe

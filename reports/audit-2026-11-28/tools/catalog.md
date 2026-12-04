# Hayato tool catalog (audit 2026-11-28)

Sources: `evidence/surfaces.csv`, `evidence/keymap.csv`, REPORT.md section 8, `hayato menu --rows` (40 root rows), `hayato menu settings --rows` (54 rows) / `--sections` (7), `hayato --help`, `menu/table.rs` (`ROOT` rows start at table.rs:180, `PALETTE_EXTRA` at table.rs:633, `BAR_MENU_KEYS` at table.rs:886), `command.rs` (COMMANDS), 24-keys.conf.

Path abbreviations: `T` = `desktop/rust/crates/hayato-cli/src/menu/table.rs`; `C` = `desktop/rust/crates/hayato-cli/src/command.rs`; `K` = `desktop/uis/sway/files/etc/sway/config.d/24-keys.conf`; `W` = `desktop/uis/sway/files/home/.config/waybar/config.jsonc`; `D` = `desktop/uis/sway/files/usr/share/applications/org.hayato.<x>.desktop`; `S` = `desktop/rust/crates/hayato-cli/src/system/`; `M` = manual in `desktop/uis/sway/files/usr/share/doc/hayato/`.
"root" = Alt+Space root menu (Group, ROOT row); "pal" = palette-only row (PALETTE_EXTRA, Alt+Space then type, or `hayato menu palette`). Every `hayato <word>` below is `hayato menu <word>` unless it is a top-level command. Every `hayato-<x>`/`bar-<x>` is an argv0 symlink to `/usr/bin/hayato` in `~/.config/bin` unless marked "script". Where a tool's manual page is a section of 02/04, the page is given as `02`, `04` etc.

Maturity: no `TODO`/`FIXME`/`todo!()`/`unimplemented!()` marker exists in any non-test source under `desktop/rust/crates` (grep, 2026-11-28; only `HAYATO_NOTIFY_STUB` test hooks in `hayato-ui/src/card/send.rs`). "complete" below therefore means "no marker and no audit finding of missing function"; "partial" is stated only when the code, docs or an audit ID say so.

## 1. Tool table

| # | tool | job (user's words) | entry points | manual | kind | weight | maturity | audit IDs |
|---|---|---|---|---|---|---|---|---|
| 1 | Terminal | open a terminal | root Workspace/Terminal (T:181) `foot`; Alt+Enter (config:72); Alt+Shift+Enter is browser not terminal | 04 "The terminal" | script (foot) | light | complete | - |
| 2 | Files (TUI) | browse folders with preview | root Workspace/Files (T:192) `hayato-files`; Alt+Ctrl+f (K:52); `hayato-files --search` on F20 and Super_L+Alt (sway home config:44); CLI `hayato menu files` (C:269); .desktop org.hayato.files "Files"; hayato-view/open handler; header "Hayato / ?" | 02 "Browsing files" | TUI (FilesScreen browse.rs:466) | spawns previewers/openers per entry | complete | - |
| 3 | Filer (GTK window) | folders, drag and drop, trash, devices | root Workspace/"Files (window)" (T:200) `hayato-filer ~`; Alt+Shift+f (K:58); pcmanfm.desktop alias; notify "open folder"; xdg-open directory handler | 10-files | GTK (hayato-filer ui/mod.rs:107) | 13 glib timer/thread sites, worker thread, quicklook thread | complete | C-011, EF-016, EF-006 |
| 4 | Find | every file under a folder, filtered while it walks | `hayato-find`, `hayato menu find` (C:279); Super_L+Shift (sway home config:60); no menu row, no palette row | 02 "Browsing files", 03 | TUI (FindScreen find.rs:282) | one walker thread | complete | EF-010 (header "Search") |
| 5 | Search inside files (Grep) | full-text ripgrep over home | root Workspace/"Search inside files" (T:219); Alt+Ctrl+g (K:63); CLI `hayato menu grep` (C:287) | 02 | TUI (GrepScreen grep.rs:468) | spawns rg | complete | EF-010 |
| 6 | Open / View | open a file with the program that fits it | `hayato open` (C:295), `hayato-view`, xdg-open wrapper `/usr/local/bin/xdg-open`; .desktop "Open with Hayato" (NoDisplay); `hayato menu open` (C:305) router; reached-from Files, Filer, notifications | 02, 10 | TUI (FileOpenScreen open_ui.rs:1094) | spawns the chosen opener | complete | G-015 (MCP view_open) |
| 7 | File actions | du, compress, extract, convert on a path | CLI/symlink `hayato-file-actions` (C:606); reached-from Files; no row, no key, no .desktop | 02 (one mention) | TUI (Pick) | spawns tar/zip/convert | complete | - |
| 8 | Notes | quick notes, ink notes, sign a PDF | root Workspace/Notes (T:211); Alt+Shift+n (K:75); CLI `hayato menu notes` (C:259), `--rows`; .desktop org.hayato.notes "Notes" | 04 "Notes and documents" | TUI (NotesScreen notes.rs:498) | spawns editor/ink/PDF tools | complete | EF-010 |
| 9 | Places and Drives (+Eject) | bookmarks, USB/SD mount, eject, format | root Workspace/"Places & Drives" (T:227); pal Eject drive (T:637); Waybar custom/drives right-click Places, left-click eject (W:234); CLI `hayato menu places [--eject]` (C:566); automount unit | 04 "USB sticks and SD cards", 10 | TUI (PlacesScreen places.rs:669, EjectScreen :1077) | waybar poll 5s; `hayato-automount@.service` root oneshot | complete | G-021, HI-002/D-007 |
| 10 | Download | video or audio link to ~/Downloads | root Workspace/Download (T:235); CLI `hayato menu download` (C:590); .desktop "Download" | 02 "Download" | TUI (DownloadScreen download.rs:271) | spawns yt-dlp | complete | G-025 |
| 11 | Cassette | music player: local library and Spotify | root Workspace/Cassette (T:243) `hayato-cassette --toggle`; Alt+m (config.d/35-music.conf:5); Waybar custom/cassette (W:184, poll 2s, click playerctl, right-click toggle); .desktop "Cassette"; XF86Audio keys go to playerctl, not Cassette | 09-music | TUI in scratchpad (CassetteScreen hayato-cassette/src/screen.rs:3056) | resident hidden in scratchpad, MPRIS thread, Spotify Connect receiver on LAN at launch, polled by waybar | partial (LAN receiver without login) | D-001, D-002, G-012, G-013, C-005, EF-005, EF-009 |
| 12 | Games | retro ROMs and Hayato HTML games | root Workspace/Games (T:254) `hayato menu games`; CLI `hayato menu games [--rows]` (C:340); .desktop "Games"; `hayato-games --play <id>` | 08-games | TUI library (GamesScreen games.rs:1270) + GTK WebView (hayato-games app.rs:93) | RetroArch / WebKit child processes in own process group | complete | EF-005, EF-008, EF-017, HI-015 |
| 13 | Controller | what each gamepad button does, how a pad pairs | `hayato menu controller` (C:349), Settings row "Game controller"; no root/pal row; no key | 03 "A gamepad", 08 | TUI (ControllerScreen pad.rs:117) | - | complete | EF-015 |
| 14 | Gamepad daemon | translate a pad to arrows/Enter/Escape | sway autostart `hayato gamepad` (config.d/40-gamepad.conf:6); CLI (C:103); `hayato menu controller` documents it | 03, 08 | daemon | runs for the whole session; spawns `swaymsg` every second with no pad | partial (no Tab/Space/Del) | HI-001, EF-015 |
| 15 | Browser | open the web browser | Alt+Shift+Enter (config.d/19-launcher.conf:31) `hayato-browser` (script); no menu row, no .desktop in surfaces | 04 "The browser" | script (Chromium wrapper) | Chromium | complete | - |
| 16 | Screenshot (Capture) | snap screen, area or window, annotate | root Create/Screenshot (T:266); Alt+Ctrl+c (config.d/90-screenshot-shortcuts.conf:11); PrintScreen; separate keys Alt+Ctrl+Shift+s, Alt+Shift+s, Alt+Ctrl+s (90-...:17-23) call `screenshot` script; CLI `hayato menu capture` (C:390); .desktop "Screenshot" + "Screenshot (area)"; header "Screenshot" | 02 "Screenshot, Studio, Lens & Share", 03, 04 "Capture" | TUI (CaptureScreen capture.rs:551) + script `screenshot` | spawns grimshot/swappy/tesseract/zbarimg/wf-recorder | complete (rows for OCR/QR/record also live in Lens and Studio) | EF-010 |
| 17 | Studio (+ REC HUD, Camera) | screen record, webcam video and photo snap | root Create/Studio (T:277) `hayato menu studio --task`; pal Camera (T:681) "Camera (Studio Photo)"; Alt+Ctrl+r (K:90) `hayato-studio`; Waybar custom/rec (W:175: click HUD, right-click stop); CLI (C:398) shape=Task; .desktop "Studio" and "Camera" (NoDisplay); `hayato-camera` script | 02, 04, 06 | TUI (StudioScreen studio/screen.rs:235, LiveHudScreen hud.rs:132) | spawns wf-recorder x264 CPU encode, mpv camera overlay; waybar poll 1s | complete | D-007, EF-011 (REC LIVE title) |
| 18 | Lens | read text (OCR), scan QR/link or translate | root Create/Lens (T:288) `hayato menu lens --detach`; Alt+i (K:87); CLI (C:414); .desktop "Lens"; header "Lens" | 02 | TUI (LensScreen lens.rs:442) | spawns slurp/grim/tesseract/zbar | partial (exits with no window from a terminal) | D-008 |
| 19 | QR code | Wi-Fi network or custom text as a QR | pal QR code generator (T:700); CLI `hayato menu qr` (C:406); reached-from Capture ("Make a QR code"), Lens, Share, Connect; no root row, no key | 02, 04 "QR Codes" | TUI (QrScreen qr.rs:448) | qrencode | complete | EF-004 |
| 20 | Share (+ Drop) | send/receive files, links, clipboard and Wi-Fi QR | root Create/Share (T:299) `hayato share`; Alt+Ctrl+u (K:93); pal Drop (T:689) "Drop (Receive from Phone)" opens Share in Receive mode; CLI `hayato share` (C:430), `hayato menu drop` (C:422); `hayato-share`/`hayato-drop` symlinks; .desktop "Share" only | 02, 05; LocalSend only in 02 | TUI wide (ShareScreen share/screen.rs:658) | starts an HTTP server (session token in clear), LocalSend via curl | partial (insecure by finding) | G-006, G-007, G-010, G-022, G-023 |
| 21 | Connect | encrypted phone-to-computer hub: pairing QR, clipboard, files, links | root Create/Connect (T:310) `hayato connect`; Waybar custom/connect (W:270, poll 5s, click starts LAN server); CLI (C:438); .desktop "Connect"; no key | 02, 05, spec "Hayato Connect" (HI-027: ships as "Draft") | TUI wide (ConnectScreen connect/screen.rs:1448) | TLS accept loop with thread-per-socket, `dbus-monitor` child (alerts.rs:47), LAN listener | partial (draft spec, unauthenticated unpair) | G-001..G-005, G-011, G-019, G-024, G-025, C-004, D-006, HI-027 |
| 22 | Clipboard | paste history and saved images | root Utilities/Clipboard (T:322); Alt+Ctrl+v (K:84); CLI `hayato menu clip` (C:374); .desktop "Clipboard" | 02 "Clipboard history", 04 | TUI (ClipScreen clip.rs:842) + autostart `hayato-clipboard start` | resident `wl-paste --watch cliphist store` (config.d/27-clipboard.conf:15) | complete | EF-006, G-019 |
| 23 | Calculator | an expression parser | root Utilities/Calculator (T:~333); Alt+c (K:69); CLI (C:454); .desktop "Calculator" | 04 | TUI (CalcScreen calc.rs:159) | - | complete | C-010 |
| 24 | Emoji | the emoji table, insert at cursor | root Utilities/Emoji; Alt+Ctrl+e (K:96); CLI (C:382); .desktop | 02 "Emoji", 04 | TUI (EmojiScreen emoji.rs:158) | wtype | complete | - |
| 25 | Colour | pick a pixel and show the palette | root Utilities/Colour; CLI `hayato menu colour`, symlink `hayato-color` (C:462); no .desktop, no key | 04, 05 | TUI (ColourScreen colour.rs:236) | hyprpicker-style grim pick | complete | - |
| 26 | Reminders | write it now, be told later | root Utilities/Reminders (T:366); CLI (C:446); no key, no .desktop; reminder toast notification | 04 "Reminders" | TUI (RemindScreen remind.rs:462) | transient `systemd-run --user` timer per reminder (remind.rs:755) | complete | - |
| 27 | Password | 32 random characters to clipboard | root Utilities/Password (T:377) `menu:password` (in-menu action); no CLI, no key, no .desktop | 05, 04 | in-menu action | - | complete | - |
| 28 | Translate | translate selected text or clipboard | Alt+Ctrl+t (K:99) `translate`; CLI `hayato menu translate` (C:614); Settings row "Translate"; no root or palette row; no .desktop | 04 "Translate", 04 "Text in other languages" | TUI (TranslateScreen translate.rs:523) | network call to Google/MyMemory | complete | EF-010 (header "Translate Studio") |
| 29 | Media (MPRIS) | what is playing, transport keys | pal Media controls (T:711); CLI `hayato menu media` (C:358); Settings row "Media"; .desktop "Media"; XF86Audio* go straight to playerctl | 09-music, 05 | TUI (MediaScreen media.rs:315) | - | complete | - |
| 30 | Agent session | the default agent, in ~/Work | root AI/Agent session (T:386) `hayato-agents --default` | 07-agents | TUI (AgentsScreen) in foot | spawns the agent CLI | complete | G-014, G-016 |
| 31 | Agents | Claude Code, Codex and the others | root AI/Agents (T:405); Alt+Shift+a (K:22); CLI `hayato menu agents` (C:558); .desktop "Agents" | 07-agents | TUI (AgentsScreen agents.rs:698) | spawns agent CLIs | complete | G-016 |
| 32 | Ask | one question, the answer here | root AI/Ask (T:397) `menu:ask`; CLI `hayato ask` (C:219); .desktop "Ask" | 02 "The root menu, the palette and Ask", 07 | TUI Pick | calls default agent | complete | G-014 |
| 33 | Quake console | drop-down agent console | Alt+` (K:111) `hayato-quake`; CLI `hayato quake` (C:248); scratchpad app_id hayato-quake (config.d/34-agent-console.conf:11); no menu row | 07-agents (documents keys that do not exist) | script/CLI (foot --app-id=hayato-quake) | resident scratchpad window | complete | EF-002, HI-012 |
| 34 | Dictation | speak, and it is typed | root AI/Dictation (T:413) `dictate`; Alt+Ctrl+x press/release (K:18-19); CLI `hayato menu dictate` (C:622); `dictate-model` script; .desktop "Dictation"; recording toast | 04 (whisper-cli), 02 | CLI/daemon-ish script | detached `--watch-notify` self-process (dictate.rs:214), whisper-cli, wtype | complete | - |
| 35 | Local model | a 1.7B model, offline, on four cores | root AI/Local model (T:421) `hayato-model` (script); Alt+Ctrl+m (K:102); .desktop "Local model" | 04 "A local model" | script | llama server, 4 cores | complete | - |
| 36 | MCP server | the desktop's tools for an agent over stdio | `hayato mcp` (C:312), `--tools`; no UI | 07 "The desktop the agent can drive" | daemon (stdio) | long-lived per agent | complete | G-015, G-016, D-009, HI-016 |
| 37 | Settings | quick settings, 7 sections / 54 rows | root System/Settings (T:~427); Alt+o (K:66); Waybar backlight right-click; CLI `hayato menu settings [--rows|--sections|--status]` (C:187); .desktop "Settings" | 04 "Quick settings", 05 | TUI (SettingsScreen settings.rs:1391) | spawns nmcli/bluetoothctl/etc to read state | complete | EF-010 |
| 38 | Wi-Fi / Network | pick a network | root System/Wi-Fi (T:438) `bar-net`; Alt+Ctrl+w (K:43); Waybar network click (W:279); CLI `hayato menu net` (C:550); .desktop "Wi-Fi" plus "Wi-Fi (nmtui)"; Settings rows "Wi-Fi radio/networks/Network sign-in" | 05 "Hotel and airport Wi-Fi" | TUI (NetScreen net.rs:874) | waybar builtin poll 3s | complete | EF-010 (header "Wi-Fi") |
| 39 | Bluetooth | scan, connect, disconnect | root System/Bluetooth (T:446); Alt+Ctrl+b (K:40); Waybar custom/bluetooth (W:252, poll 30s); CLI (C:478) `bar-bt`; .desktop; Settings rows | 04, 05 | TUI (BluetoothScreen bluetooth.rs:693) | poll 30s | complete | - |
| 40 | Audio output (mixer) | switch sink, mute, app mixer | root System/Audio output (T:457); Alt+Ctrl+a (K:37) and Shift+XF86AudioMute (K:108); Waybar pulseaudio click (W:307); CLI (C:470) `bar-audio`; .desktop "Audio output"; Settings rows "Audio output/Volume per application"; volume keys via `osd` script | 04, 05 | TUI (AudioScreen audio.rs:758; header "Audio & Per-App Mixer") | - | complete | EF-010 |
| 41 | Themes (+ next theme, next wallpaper) | browse and preview palettes and wallpapers | root System/Themes (T:468) `hayato-theme-picker`; Alt+Shift+t (K:105); pal Next theme (T:816, Alt+Ctrl+Shift+t, 33-theme.conf:13); pal Next wallpaper (T:827, Alt+Shift+w, 33-theme.conf:15); CLI `hayato theme` (C:228), `hayato menu theme [--list]` (C:630); .desktop "Themes"; Settings rows Theme/Wallpaper/Next preset | 02 "The theme and the icons", 04 "Themes" | TUI (ThemePickerScreen theme_picker.rs:395; header "Theme & Appearance") | rewrites config, reloads bar/sway | complete | HI-014 |
| 42 | Notifications history + DND | history and do-not-disturb | root System/Notifications (T:476); Alt+Ctrl+n (K:72); CLI `hayato menu notify` (C:366); .desktop "Notifications"; Settings rows | 05 "Notifications" | TUI (NotifyScreen notify.rs:335) | - | complete | - |
| 43 | Notification daemon + CLI | show cards, send cards | autostart `hayato-notify` (config.d/20-notifications.conf:5), D-Bus service file; `hayato notify` (C:238); control keys Alt+Enter-style `hayato-notify --control act-newest/dismiss-*` (K:76-81); `notify-send` | 05 "Notifications" | daemon | resident D-Bus server thread (main.rs:113), `set_var` from thread | complete | C-014 |
| 44 | Software | discover apps by task, updates and cleanup | root System/Software (T:487); Alt+Shift+p (K:49); Waybar custom/updates click (W:203); CLI `hayato menu software` (C:672); Settings rows "Software catalog/System updates"; Setup step 6 | 04 "Hayato Software" | TUI task (SoftwareScreen software/mod.rs:1817) | spawns apt | complete | EF-018, HI-003 |
| 45 | Packages | search, then install via apt | root System/Packages (T:498); Waybar updates right-click (W:203); CLI `hayato menu pkg` (C:526); no key, no .desktop | 05, 04 | TUI (PkgScreen pkg.rs:625) | spawns apt | complete | EF-019 |
| 46 | Updates indicator | count of upgradable packages | Waybar custom/updates (W:203) `bar-updates` script, polled every 6h and at Waybar start | 04 | Waybar script | `apt list --upgradable` at start | complete | HI-003, HI-002 |
| 47 | Developer | profile export/restore and diagnostics | root System/Developer (T:509); Alt+Ctrl+d (K:26); CLI `hayato menu dev` (C:534); .desktop "Developer"; sub-screen ExportSetupScreen (dev.rs:969); `hayato-profile` script | 05 "Health and backups", 04 "Your profile, on a stick" | TUI (DevScreen dev.rs:336) | spawns tar/gpg | complete | A-024 |
| 48 | Learn (manual) | the manual, with search | root System/Learn (T:520); Alt+Shift+/ (K:15); CLI `hayato menu learn` (C:510); .desktop "Learn" | self (all pages) | TUI (LearnScreen learn.rs:1429; header "Learn · Field Manual") | - | complete | EF-009 |
| 49 | Keybindings | every binding, from the config | root System/Keybindings (T:531); Alt+/ (K:12); CLI `hayato menu keys [--rows]` (C:518); .desktop "Keybindings"; header "Keys" | 03 | TUI (KeysScreen keys.rs:435) | parses sway config | complete | EF-001, HI-011, EF-010 |
| 50 | About | kernel, uptime, memory, battery | root System/About (T:542); CLI `hayato menu about` (C:542); .desktop "About Hayato" | 01, 05 | TUI (AboutScreen about.rs:624) | - | complete | - |
| 51 | VPN | WireGuard and OpenVPN client | pal VPN (T:849); Alt+Shift+v (K:46); Waybar custom/vpn click (W:261, poll 10s); CLI (C:681); Settings row; no root row, no .desktop | 05 "VPN (WireGuard & OpenVPN)" | TUI (VpnScreen vpn.rs:2381) | poll 10s | complete | - |
| 52 | DNS | the resolver this connection uses | pal DNS (T:741); CLI (C:165); Settings row; no key | 05 "DNS resolvers" | TUI (DnsScreen dns.rs:330) | - | complete | - |
| 53 | Time zone | set the zone and network time | pal Time zone (T:752); CLI `hayato menu tz` (C:156); Settings "Date & time" | 05 "Time zone" | TUI (TzScreen tz.rs:202; menu says Time zone, CLI says tz) | - | complete | - |
| 54 | Display | arrange the external monitor | pal Display arrangement (T:760); Alt+Ctrl+Shift+d (K:31) `hayato-display --panel-on`; CLI (C:146); Settings rows; hotplug unit | 04 "An external monitor" | TUI (DisplayScreen display.rs:1789) | root oneshot `hayato-display-hotplug.service` | complete | HI-017, B-013 |
| 55 | Remote Desktop (VNC) | share screen read-only or with control | pal Remote Desktop (VNC) (T:722); Waybar custom/vnc (W:225, poll 10s, click starts server); CLI (C:176); Settings row | 05 "Looking at the screen from another machine" | TUI (VncScreen vnc.rs:502) | starts wayvnc listener | complete | G-018 |
| 56 | SSH | remote login status | pal SSH (T:730); CLI (C:199); Settings row "Remote login (SSH)"; no key | 05 "Remote login (ssh)" | TUI (SshScreen ssh.rs:257) | toggles ssh.service | complete | G-018 |
| 57 | Swap | a card as more memory | pal Auxiliary swap (T:776); CLI (C:136); no key | 05 | TUI (SwapScreen swap.rs:625) | root helper | complete | - |
| 58 | Format | erase a stick or a card | pal Format a disk (T:784); CLI (C:126); reached-from Places; header "Format Studio" | 04 | TUI (FormatScreen format.rs:375) | root mkfs | complete | A-021 |
| 59 | Free space (Clean) | what is using it, clean up | pal Free space (T:768); CLI `hayato menu clean` (C:574); Settings row "Free space"; Setup step 8 | 05 | TUI (CleanScreen clean.rs:610) | spawns du/journalctl | complete | - |
| 60 | Kill | the heaviest twenty processes | pal End a process (T:800); CLI (C:582); Waybar custom/sysmon click opens btop/ncdu instead; no key; header "Processes" | 05, 04 | TUI (KillScreen kill.rs:390) | - | complete | EF-010 |
| 61 | Window switcher | focus or close any window | pal Window switcher (T:659); Alt+Tab (config.d/19-launcher.conf:23); CLI (C:494); header "Windows" | 03 "Windows" | TUI (WindowScreen window.rs:208) | sway IPC | complete | - |
| 62 | Applications (launcher) | desktop entries, icons, frecency | pal Applications (T:648); Alt+d (19-launcher.conf:20); Super_L release (sway home config:26); CLI (C:486); .desktop "Hayato Menu" separately opens the root menu | 02 "Adding things to the launcher" | TUI (AppsScreen apps.rs:425) | reads .desktop files | complete | EF-020 |
| 63 | Run command | PATH completion | pal Run command (T:670); Alt+Shift+d (19-launcher.conf:26); CLI (C:502) | 02 | TUI (RunScreen run.rs:194) | PATH scan | complete | - |
| 64 | Keyboard layout | switch layout via sway IPC | CLI `hayato menu layout` (C:598); Settings row "Keyboard layout"; Waybar custom/keyboard-layout (W:243, poll 10s, `bar-key` script); no root/pal row | 04 | TUI Pick + bar script | poll 10s | complete | HI-002 |
| 65 | Hayato Menu (root + palette) | the session menu | Alt+Space (K:34) `bar-menu`; Waybar custom/brand and brand-dot click (W:73,80); `hayato menu`, `hayato menu palette` (C:72,209); .desktop "Hayato Menu"; header "Hayato" | 02 "The root menu, the palette and Ask" | TUI (MenuScreen screen.rs:542) | spawns child per action; frecency store | complete | C-009, EF-003, HI-010 |
| 66 | Setup Assistant | guided 8-step setup | pal Setup Assistant (T:838); `hayato menu setup [--step|--status]` (C:689); Settings > System > Setup Assistant; first-boot via hayato-welcome; header "Personal Setup Assistant" | 01 | TUI (SetupScreen setup/mod.rs:1100) | spawns probes (nmcli, ufw, speaker/mic tests) | complete | EF-012 |
| 67 | Welcome / Mission Briefing | first-login card and 4-tab reference | `hayato-welcome` script (first login); `hayato menu welcome [--briefing]` (C:699); no row | 01 | TUI (WelcomeScreen welcome.rs:1185) | - | partial (advertises unbound Alt+Ctrl+K) | EF-001, HI-011 |
| 68 | Installer | copy this system to the internal disk | pal Install Hayato (T:792); `hayato-installer`/`hayato installer` (C:~650); .desktop "Install Hayato"; Dev/Setup mentions; header "System Installer" | 05 "Install Hayato" | TUI wizard (InstallerScreen installer/ui.rs:701) | rsync of whole system, root | complete | C-001, C-002, C-003, C-012, A-007, A-020, A-021 |
| 69 | Greeter | themed login screen over greetd | `hayato greeter` (C:656), session greetd | 05, 06 | TUI Full (GreeterScreen greeter/screen.rs:1000) | greetd client | complete | G-020 |
| 70 | Greeter settings | login defaults, user pills, clock | pal Greeter settings (T:860); `hayato menu greeter` (C:664); Settings row "Login screen" | 05 | TUI (GreeterSettingsScreen greeter/settings.rs:599) | - | complete | - |
| 71 | Task view | reattach to a long operation | `hayato task attach` (C:332), `task stop` (C:322); `hayato-task`; opened by Studio/Theme/Software/Setup/Greeter (Task shape) | 02 "The task screen" | TUI (TaskView hayato-ui/src/task.rs:1105) | 3 threads + detached runner child | complete | - |
| 72 | System monitor (sysmon) | CPU/RAM/temp on the bar | Waybar custom/sysmon (W:132) `hayato sysmon --bar`, poll 5s + signal 8, click foot btop, right-click ncdu; CLI `hayato sysmon` (C:710) | 04 (one mention), 02 "btop" | Waybar JSON + external TUI | poll 5s | complete | D-007, HI-002 |
| 73 | Lock | lock the screen | root Session/Lock (T:~560) `sway-lock`; Alt+Ctrl+l (config.d/21-lock-screen.conf:7); XF86Sleep; swayidle; .desktop "Lock screen" | 05 | script | swayidle resident | complete | - |
| 74 | Screensaver | idle screensaver | root Session/Screensaver `hayato-screensaver` (script); .desktop; swayidle (config.d/23-hayato-screensaver.conf:67); `hayato-idle` script | 06, 05 | script | swayidle | complete | - |
| 75 | Power | lock, sleep, hibernate, log out, reboot, shut down | root Session/Power `menu:power`; Alt+Esc (21-lock-screen.conf:10); Alt+Shift+e logout (config:81); Waybar battery click `bar-power`; CLI `hayato menu power` (C:113); .desktop "Power menu" | 05 "Suspend and hibernate", 03 | in-menu list (Power) | - | complete | - |
| 76 | Suspend / Hibernate | sleep until asked / needs disk swap | pal Suspend, Hibernate (T:871, 879); Alt+Ctrl+Esc suspend, Alt+Shift+Esc lock+suspend (config.d/22-sleep.conf); scripts `sway-suspend`, `sway-hibernate`; .desktops | 05 | script | - | complete (hibernate depends on swap) | B-013 |
| 77 | Night light | warm the screen at sunset | Settings row "Night light"; `night-light` script (autostart `night-light login`, config:250); no root/pal row, no key | 04 "The night light" | script | systemd timer/geo | partial (hard-coded Guadalajara coordinates) | HI-018 |
| 78 | Tablet mode | on-screen keyboard and rotation | switch events `tablet:on/off` (config.d/28-tablet.conf:25-26); Settings rows "Tablet mode/Calibrate rotation/Rotation"; `tablet-mode` script | 03 "Tablet mode" | script | - | complete | - |
| 79 | OSD / brightness / volume | volume, brightness, mic mute overlays | XF86 keys (20-brightness.conf, 21-volume.conf), Alt+Shift+m mic mute; `osd` script; Waybar backlight | 03 "Sound, light and screenshots" | script | - | complete | - |
| 80 | Busy indicator | a command is busy | `busy`/`bar-busy` scripts; Waybar custom/busy (W:195, poll 1s) | - (undocumented) | script | poll 1s | complete | D-007 |
| 81 | Sway window/bar plumbing | brand, workspaces, clock, privacy, battery, tray | Waybar sway/workspaces, sway/mode, clock (right-click mode), privacy, idle_inhibitor, battery, tray, `workstyle` autostart | 03 | Waybar built-ins | polls clock 30s, battery 30s | complete | EF-019 |
| 82 | tmux / lazygit / nmtui launchers | terminal tools as app entries | .desktop only: org.hayato.tmux, org.hayato.lazygit, org.hayato.wifi-nmtui; reached via Applications (Alt+d) | 04 (tmux, lazygit mentions) | external TUI | - | complete | - |

Total tools: **82** (the "tool" definition merges symlink, CLI, screen and .desktop; sub-screens such as ExportSetupScreen, EjectScreen, LiveHudScreen and the generic `Picker` (system/pick.rs:394) are folded into their parent; Waybar built-ins are folded into row 81; services without UI such as irq-balance, automount and polkit are excluded).

## 2. Overlap clusters

There are 15 clusters. Entry points counted from the table above.

### C1. Capture / Studio / Camera / Lens / QR / Screenshot
- Duplicated: three root rows (Screenshot, Studio, Lens) plus palette-only Camera and QR. Screenshot (capture.rs) still carries rows for OCR ("Text from an area"), QR scan ("QR code from an area"), "Make a QR code", "Record" and "Webcam overlay" (02 "Screenshot, Studio, Lens & Share" lines 357-410), which Lens (OCR, QR, translate) and Studio (record, webcam) also own. Camera is a second launch of Studio (T:681 "Camera (Studio Photo)", .desktop NoDisplay, `hayato-camera` script). Four sway keys exist for plain screenshots (`screenshot` script, 90-screenshot-shortcuts.conf:17-23) beside Alt+Ctrl+c (Screenshot TUI).
- Unique: Studio owns encoding and the live HUD/Waybar REC module; Lens is the only one that translates; QR is the only text-to-QR tool; the `screenshot` script is the only no-UI path.
- Inconsistent: .desktop name "Screenshot" is `hayato-capture`, but the manual calls the tool "Capture" and the CLI is `menu capture`; Lens .desktop uses `--detach`, root row also `--detach` but palette/CLI do not (D-008); QR has no root row nor key (palette only) and its key bar contradicts Ctrl+C (EF-004).

### C2. Share / Drop / Connect / LocalSend
- Duplicated: Share (send/receive files, links, clipboard, Wi-Fi QR, LocalSend), Drop (the same Share screen in Receive mode, `menu drop` Wide shape C:422 is a separate shape from `share` C:430), Connect (phone pairing, clipboard, files, links). All three move files and the clipboard to a phone over LAN, each with its own server (HTTP in Share, TLS in Connect).
- Unique: Share has LocalSend and "offline QR"; Connect has persistent pairing, phone notifications (dbus-monitor) and folder sync; Drop is only a mode.
- Inconsistent: Share has a key (Alt+Ctrl+u), Connect has none; Drop only in the palette; Waybar has a Connect module but no Share module; LocalSend is named only in 02-menus; all three reach `~/Downloads` with default perms (G-025).

### C3. Files / Filer / Find / Grep / Search / Open / Places / File actions
- Duplicated: Files (TUI) and Filer (GTK) both browse; Files has `--search` (F20, Super_L+Alt) which overlaps Find (Super_L+Shift); Find and Grep both search (name vs content) but only Grep has a root row; Places overlaps both file browsers' device lists (Filer Places, 10-files) and Settings "Auto-mount".
- Unique: Filer has drag and drop, tabs, quicklook, staging shelf; Files is the only preview-in-terminal browser; Open is the xdg-open handler; File actions (compress/extract/convert) has no entry other than CLI/Files.
- Inconsistent: Find reachable only by Super_L+Shift or CLI; header "Search" for Find vs "Search inside files" for Grep (EF-010); Files vs "Files (window)" naming differs from .desktop "Files" (TUI) with no .desktop for Filer other than the pcmanfm alias; Esc does nothing in Filer main view (EF-016).

### C4. Notes / Clipboard / Reminders / Dictation / Ask
- Duplicated: Notes (quick notes), Clipboard history (saved images/text), Reminders (write-it-now) all store short text; Dictation types into the focused app and Ask answers a prompt; Ask and Agent session both talk to the default agent.
- Unique: Notes owns ink/PDF signing; Clipboard owns the watcher daemon; Reminders owns transient systemd timers; Dictation owns whisper-cli.
- Inconsistent: Notes and Clipboard have keys; Reminders, Ask, Password and Agent session do not; Ask has a .desktop but Reminders does not; "Copy" is Enter, Ctrl+Y, c or Ctrl+C by screen (EF-006).

### C5. Settings vs individual pickers
- Duplicated: Settings (54 rows) re-exposes Wi-Fi, Bluetooth, DNS, VPN, SSH, VNC, Night light, Display, Audio, Media, Theme/Wallpaper, Notifications, Greeter, Auto-mount, Software, Updates, Free space, Keyboard layout, Controller, Translate, Setup Assistant, Clipboard history, Time. Each of these also has its own root row, palette row, key or CLI. Settings rows run the individual picker (`runs` column of `--rows`) rather than editing in place for many entries.
- Unique to Settings: Bar position/density/modules, window corners/shadows/blur/animations, idle and lock, battery care/power profile, hostname, locale, default apps, change password, firewall, reduced motion, on-screen keyboard.
- Inconsistent: Settings section label "Display & Sound" vs "Display" tool vs "Display arrangement" row vs header; root menu lists Wi-Fi, Bluetooth, Audio, Themes, Notifications as top-level rows while DNS, VPN, Display, SSH, VNC, Time zone are palette-only although all are Settings rows; the Waybar backlight right-click opens Settings but battery click opens Power.

### C6. Package management: Software / Packages / Updates indicator
- Duplicated: Software (task-based discovery, APT details, updates, cleanup) and Packages (apt search then install) both install; Waybar updates module opens Software (click) and Packages (right-click); Settings has "Software catalog" and "System updates"; Setup step 6 has an APT browser and bundles.
- Unique: Software has catalog bundles and cleanup; Packages is the raw apt search; bar-updates shows the count.
- Inconsistent: only Software has a key (Alt+Shift+p); Packages has none; manual 04 names "Hayato Software", 05/02 refer to "pkg"; right-click semantics on Waybar differ per module (EF-019).

### C7. Setup / Welcome / Learn / Keys / About
- Duplicated: Welcome (first login card, 4-tab Mission Briefing) and Setup Assistant (the same first-boot flow, `welcome` redirects to it) and Learn (the manual) and Keys (key list) all teach the desktop; About and Setup step 1 both show machine facts; the 01-welcome manual page and hayato-welcome text both advertise keys.
- Unique: Setup performs changes and has an 8-step status; Learn searches the manual; Keys is generated from the sway config; About shows kernel/boot data.
- Inconsistent: Welcome and README advertise Alt+Ctrl+K, which is not bound (EF-001, HI-011); Keys key is Alt+/ and Learn is Alt+Shift+/; Welcome has no root row.

### C8. Games / Cassette / Media
- Duplicated: Media (MPRIS controls), Cassette (player), XF86Audio keys (straight to playerctl, bypassing both), Waybar custom/cassette, Settings row "Media". Games overlaps Controller and the gamepad daemon.
- Unique: Cassette owns the local library, Spotify and lyrics; Media is the transport view for any MPRIS player; Games owns launch of ROMs/HTML games.
- Inconsistent: Cassette is Alt+m but starts hidden in the scratchpad and is resident (D-002); Media palette-only; Ctrl+S/Ctrl+F/Ctrl+R and Ctrl+Q differ between Games and the rest (EF-005, EF-008).

### C9. System monitor / btop / Kill / Clean
- Duplicated: sysmon bar module (click opens btop, right-click ncdu) vs Kill (heaviest 20 processes) vs Clean (disk) vs About (memory/uptime).
- Unique: sysmon is the only always-visible indicator; btop/ncdu are outside Hayato's TUI frame.
- Inconsistent: btop and ncdu are launched only from the bar and not documented as tools (04 has one mention); Kill has no key; Clean/Kill/Swap/Format/Places overlap "storage and processes" with no common group.

### C10. Launchers: Menu / Apps / Run / Window / Palette
- Duplicated: Alt+Space root menu, Alt+d Applications, Alt+Shift+d Run, Alt+Tab Window, Super_L release (Applications), palette (all rows). The root menu is also what Waybar brand click and .desktop "Hayato Menu" open.
- Unique: Apps handles .desktop and frecency; Run handles PATH; Window handles windows.
- Inconsistent: Applications, Run, Window are palette-only rows though they are the most-used keys.

### C11. Network entry points
- Duplicated: Wi-Fi/Net, VPN, DNS, SSH, VNC, Connect, Bluetooth, Settings "Network" section; .desktop provides both "Wi-Fi" (`bar-net`) and "Wi-Fi (nmtui)".
- Inconsistent: only Wi-Fi, Bluetooth, VPN have keys; Waybar has modules for network, bluetooth, vpn, vnc, connect but not ssh/dns.

### C12. Session / power: Lock / Screensaver / Power / Suspend / Hibernate / Logout
- Duplicated: Power menu offers Lock, Suspend, Hibernate, Log out, Reboot, Shut down; the root Session group also lists Lock, Screensaver and Power; palette adds Suspend and Hibernate; keys exist for lock (Alt+Ctrl+l), power (Alt+Esc), logout (Alt+Shift+e), suspend (Alt+Ctrl+Esc), lock+suspend (Alt+Shift+Esc), plus XF86Sleep, XF86ScreenSaver.
- Inconsistent: Hibernate row in palette without swap precondition shown; Lock key and XF86Sleep both lock, not suspend.

### C13. Theme / appearance
- Duplicated: Themes picker, `hayato theme` CLI, Next theme / Next wallpaper keys and palette rows, Settings rows Theme/Wallpaper/Next preset/Use theme wallpaper/Bar/Window effects, Setup step 4, Greeter settings (theme default).
- Unique: Picker has live preview.
- Inconsistent: root says "Themes", header "Theme & Appearance", CLI `menu theme`, .desktop "Themes", Settings section "Appearance", palette "Theme Selector" (key `theme-picker`).

### C14. Disks and install: Places / Eject / Format / Swap / Clean / Installer / Dev backup
- Duplicated: Eject and Format reached from Places and the palette; Swap and Clean also in Setup step 8; backup in Dev, Setup step 8 and Settings; Installer in palette, .desktop and Setup.
- Inconsistent: root only lists Places; all others palette-only.

### C15. Terminal-session tools: Terminal / tmux / Quake / Agent session / Browser
- Duplicated: Terminal (Alt+Enter), tmux (.desktop only), Quake (Alt+`, scratchpad) and Agent session (root row) all open a foot terminal with a program; documented scratchpad keys do not exist (EF-002, HI-012).
- Inconsistent: Browser has a key but no root or palette row.

## 3. Discoverability gaps

### 3.1 Tools with no root row and no palette row (reachable only by key, CLI, bar or other tool)
| tool | reachable via | evidence |
|---|---|---|
| Find (#4) | Super_L+Shift, `hayato-find` CLI | no `find` key in T (grep: 0 hits in table.rs) |
| Translate (#28) | Alt+Ctrl+t, CLI, Settings row | no `translate` key in T |
| Keyboard layout (#64) | CLI, Settings row, Waybar | no row |
| Controller (#13) | CLI, Settings row | no row |
| Welcome / Briefing (#67) | first login, CLI | no row, only `setup` is in palette |
| Quake console (#33) | Alt+`, CLI | no row |
| Browser (#15) | Alt+Shift+Enter, script | no row, no .desktop in surfaces |
| File actions (#7), Open/View (#6) | CLI, other tools, xdg-open | no row |
| sysmon (#72) | bar only | no row; click opens btop/ncdu not Hayato |
| Night light (#77) | Settings row, script | no row |
| Task view (#71), Greeter (#69), MCP (#36), notify daemon (#43), Gamepad daemon (#14) | CLI/autostart only | by design, but not listed in the manual index |
| Busy indicator (#80), Tablet mode (#78), OSD (#79) | scripts/keys | no row |
| tmux / lazygit / nmtui (#82) | .desktop via Applications only | no row |

### 3.2 Tools reachable only by CLI or only by one key
- CLI only: file-actions, controller (plus Settings), layout (plus Settings), find (plus Super_L+Shift), `hayato notify`, `hayato theme`, `hayato mcp`, `hayato task`, `hayato installer` also palette.
- Key only (no .desktop, no CLI documented beyond symlink): Screenshot keys Alt+Ctrl+Shift+s / Alt+Shift+s / Alt+Ctrl+s (script `screenshot`), mic mute Alt+Shift+m, Alt+Ctrl+Shift+t / Alt+Shift+w (palette rows exist), notification controls (Alt+Enter-family `act-newest`, `dismiss-*`), dictate press/release (Alt+Ctrl+x).

### 3.3 Keys with no menu row
Alt+Shift+Enter (browser), Alt+` (quake), Alt+Tab (palette-only row exists), Alt+Ctrl+x (dictation row exists, key not shown in row), Alt+Shift+m, Alt+Ctrl+Esc, Alt+Shift+Esc, Alt+Ctrl+Shift+d (display panel), Alt+i (Lens root row exists), Super_L+Shift (Find has no row), F20 / Super_L+Alt (`hayato-files --search`), the three `screenshot` script keys, Alt+Shift+e (logout; Power row exists).

### 3.4 Menu rows with no key
Root rows with no sway key: Places & Drives, Download, Games, Connect, Reminders, Password, Agent session, Ask, Colour, Packages, About, Screensaver, Camera/Drop/QR (palette). Palette rows with no key: Eject, Camera, Drop, QR, Media, VNC, SSH, DNS, Time zone, Clean, Swap, Format, Install, Kill, Setup, Greeter settings, Hibernate. (Keyed rows: Terminal, Files, Filer, Notes, Grep, Cassette, Screenshot, Studio, Lens, Share, Clipboard, Calculator, Emoji, Dictation, Local model, Agents, Settings, Wi-Fi, Bluetooth, Audio, Themes, Notifications, Software, Developer, Learn, Keys, Lock, Power.)

### 3.5 In the manual but not reachable / reachable but undocumented
- Documented but not reachable: Alt+Ctrl+K in 01-welcome, README, hayato-welcome (EF-001, HI-011); scratchpad keys in 07-agents (EF-002, HI-012); `Window (Alt+Tab)` and `Run (Alt+Shift+D)` consistent.
- Reachable but undocumented or barely documented: Busy indicator (`busy`/`bar-busy`), `bar-key`, `hayato-idle`, `hayato-image-hint`, `hayato-thumbnail`, `dictate-model` (no manual section), sysmon (one mention in 04), file-actions (one mention in 02), `hayato menu open` router, `hayato menu controller --rows`, the Waybar right-click semantics (EF-019), LocalSend (02-menus only), Quake console (only in 07-agents with wrong keys).

### 3.6 Name drift across entry points (menu label / window header / .desktop Name / CLI)
| tool | root/palette label | window header | .desktop Name | CLI |
|---|---|---|---|---|
| Capture | Screenshot | Screenshot | Screenshot (+ "Screenshot (area)") | `menu capture`, `hayato-capture` |
| Camera | Camera (Studio Photo) | Studio | Camera | `hayato-camera` |
| Drop | Drop (Receive from Phone) | Share | - | `menu drop` |
| Files | Files / Files (window) | ? | Files | `menu files`; Filer `hayato-filer` |
| Find / Grep | Search inside files | Search / Search inside files | - | `menu find`, `menu grep` |
| Kill | End a process | Processes | - | `menu kill` |
| Clean | Free space | Free space | - | `menu clean` |
| Format | Format a disk | Format Studio | - | `menu format` |
| Keys | Keybindings | Keys | Keybindings | `menu keys` |
| Learn | Learn | Learn · Field Manual | Learn | `menu learn` |
| Theme | Themes / Theme Selector | Theme & Appearance | Themes | `menu theme`, `hayato theme` |
| Notify | Notifications | Notifications | Notifications | `menu notify`, `hayato notify` |
| Audio | Audio output | Audio & Per-App Mixer | Audio output | `menu audio`, `bar-audio` |
| Wi-Fi | Wi-Fi | Wi-Fi | Wi-Fi / Wi-Fi (nmtui) | `menu net`, `bar-net` |
| Setup | Setup Assistant | Personal Setup Assistant | - (welcome opens it) | `menu setup`, `menu welcome` |
| Install | Install Hayato | System Installer | Install Hayato | `hayato installer` |
| Window | Window switcher | Windows | - | `menu window` |
| About | About | About | About Hayato | `menu about` |
| Translate | (none) | Translate Studio | - | `menu translate` |
| Menu | Hayato Menu (.desktop) | Hayato | Hayato Menu | `hayato menu` |
| Dictation | Dictation | - | Dictation | `dictate` |
| Local model | Local model | - | Local model | `hayato-model` |
| Time zone | Time zone | Time zone | - | `menu tz` |
| Color | Colour | Colour | - | `menu colour`, symlink `hayato-color` |
These match EF-010 (header subtitles disagree with the menu rows) and add the .desktop and CLI axes.

### 3.7 Other inconsistencies
- `hayato menu --rows` prints only the 40 root rows; `hayato menu palette --rows` prints all 82 (40 root + 42 palette-only), so a check probing `menu --rows` misses the palette entries (EF-003, HI-010).
- The root menu's "Create, Capture & Share" group mixes Share and Connect (phone-to-computer) with capture tools.
- `BAR_MENU_KEYS` (T:886) lists 46 legacy keys; any key missing from ROOT or PALETTE_EXTRA is a test failure, but keys such as translate, find, layout, welcome are not in the legacy list, so they were never promoted.

## 4. Entry-point counts

| entry-point type | count | source |
|---|---|---|
| Tools (merged, this catalog) | 82 | table above |
| TUI screens (surfaces.csv `tui-screen`) | 60 | surfaces.csv |
| CLI subcommands (`cli-subcommand`) | 70 | surfaces.csv; `hayato --help` lists 70 commands |
| `~/.config/bin` entries (symlinks to hayato + scripts) | 80 (about 60 symlinks, about 20 scripts) | surfaces.csv `bin-script` |
| .desktop entries | 42 (2 NoDisplay: camera, view) | surfaces.csv |
| Root menu rows (`hayato menu --rows`) | 40 (Workspace 9 / Create 5 / Utilities 6 / AI 5 / System 12 / Session 3) | `hayato menu --rows` |
| Palette-only rows (PALETTE_EXTRA) | 42 (26 tool rows + 16 per-theme rows `theme-<name>`); `hayato menu palette --rows` prints 82 total | T:633 on |
| Waybar modules | 23 (15 with click or exec actions; 8 polled at 1 s to 10 s) | surfaces.csv |
| GTK windows | 3 (filer, filer quicklook, games WebView) | surfaces.csv |
| Sway scratchpads | 3 (quake, generic, cassette) | surfaces.csv |
| Settings sections / rows | 7 sections / 54 rows | `menu settings --sections`, `--rows` |
| Keymap bindings (keymap.csv) | 2044: tui 1563, keyd 150, sway 132, greeter 80, gtk 55, waybar 41, gamepad 23 | keymap.csv |
| Global sway keys that launch a Hayato tool | about 55 of 132 | 24-keys.conf et al. |
| Manual pages | 10 (01-welcome ... 10-files) | `M` |

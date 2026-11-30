# Fix-agent rules (audit 2026-11-28)

You fix a package of verified audit findings. Read the cited findings in the lane files under
`/home/brunux/Dev/Hayato/reports/audit-2026-11-28/` (A-core.md, B-devices.md, C-rust.md,
D-leaks-runtime.md, EF-ux-nav.md, G-security.md, HI-session-dx.md). Each finding has Where /
Evidence / Fix direction / Verdict. Skip REFUTED findings. `REPORT.md` §6 lists the new rules and
checks, and its "Owner decisions" section is binding.

## Where you work
- Only inside YOUR worktree, `/home/brunux/Dev/Hayato/.worktrees/<pkg>`, on its branch
  `fix/audit-<pkg>` (already checked out). Never edit `/home/brunux/Dev/Hayato/{core,desktop,devices}`
  directly, or another package's worktree.
- Read the owning repo's `AGENTS.md` (in your worktree) before editing, and follow it.
- The sibling repos for cross-repo discovery are at `/home/brunux/Dev/Hayato/{core,desktop,devices}`
  (read-only for you). For core tests set
  `HAYATO_DEVICES_DIR=/home/brunux/Dev/Hayato/devices HAYATO_DESKTOP_DIR=/home/brunux/Dev/Hayato/desktop`.

## Toolchain reality
- **No Rust toolchain on this host** (no cargo or rustc), and no shellcheck. CI will compile.
  Write Rust conservatively:
  - Match the surrounding code's types and imports exactly; re-read every signature you call.
  - Avoid new crates, new features and clever generics.
  - Add `#[cfg(test)]` unit tests or files in `tests/` for the logic you change, in the crate's
    existing test style.
- Shell: run `bash -n` on every script you touch, and run the repo's suite
  (`bash tests/run.sh` in core/devices, `./scripts/validate-devices.sh` in devices). Add test
  cases there for new branches.
- Run `python3 -m unittest` suites if you touch Python scripts.
- Pin any heavy local command with `taskset -c 4-7`.

## Safety
- Never run installers, image builds, mkfs/dd/wipefs/cgpt, mounts, apt install, reboot or power
  actions, or sudo writes.
- Do not touch the live session's files in `~` or `/etc`.
- No git push, no PRs, no force operations, no edits outside your worktree (except your fixlog).

## Per finding
- Fix it the smallest correct way, following the Fix direction unless the code shows a better one.
- If a fix needs a product or design decision that isn't in "Owner decisions", or would add or
  redesign a visual surface beyond the existing contracts (the UI/UX Design Gate), do NOT
  implement it: mark it `needs-decision` with a one-line question.
- Three witnesses per user-facing change:
  1. A test or check probe.
  2. A manual update in `desktop/uis/sway/files/usr/share/doc/hayato/`, if the change is in
     desktop.
  3. A concise rule in the owning `AGENTS.md` when a contract changes or a new class of check
     is added.
- All text is in English.

## Commits
- Several small commits on your branch, grouped by finding or theme. Use a conventional
  message (`fix(core): ...`) that names the finding IDs, and end it with:
  `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`
- Commit as the repo's existing user config (don't change git config).

## Fixlog
Write `/home/brunux/Dev/Hayato/reports/audit-2026-11-28/fixes/<pkg>.md`: one line per finding,
`ID | fixed | partial | skipped | needs-decision | <commit sha> | <one-line note>`. Then add the
commands you ran and their results (tests pass/fail), and anything CI must verify (Rust that was
not compiled).

## Reply
Reply to the orchestrator with ONLY ≤12 lines: counts fixed/partial/skipped/needs-decision, the
test results, and the riskiest uncompiled change to review.

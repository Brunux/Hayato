#!/bin/bash
# Verify that AGENTS.md files across Hayato and its three submodules stay
# aligned with actual repository paths and structural counts (HI-026).
set -euo pipefail

ROOT_DIR="${HAYATO_ROOT_DIR:-$(cd "$(dirname "$0")/.." && pwd)}"

python3 - "$ROOT_DIR" <<'PY'
import re
import sys
from pathlib import Path

root = Path(sys.argv[1])
errors = []

repos = [
    ("umbrella", root, root / "AGENTS.md"),
    ("core", root / "core", root / "core/AGENTS.md"),
    ("devices", root / "devices", root / "devices/AGENTS.md"),
    ("desktop", root / "desktop", root / "desktop/AGENTS.md"),
]

# Paths inside external source trees (e.g. Linux kernel) or negative-test prose
# that do not live in the Hayato checkouts.
EXTERNAL_PATHS = {
    "scripts/kconfig/merge_config.sh",
}

PREFIXES = (
    "core/",
    "desktop/",
    "devices/",
    "scripts/",
    "boot/",
    "tests/",
    "uis/",
    "kernels/",
    "rust/",
    "packages/",
    "specs/",
    "reports/",
    "site/",
    "docs/",
    "apt/",
    "brand/",
    "compositors/",
    "tools/",
)

pat = re.compile(r"`([^`\n]+)`")

for name, base, md in repos:
    if not md.is_file():
        errors.append(f"{md}: missing AGENTS.md")
        continue
    search_bases = [
        base,
        root,
        root / "core",
        root / "devices",
        root / "desktop",
        root / "desktop/rust/crates/hayato-cli",
        root / "desktop/rust/crates/hayato-ui",
        root / "desktop/rust/crates/hayato-theme",
    ]
    for lineno, line in enumerate(md.read_text().splitlines(), 1):
        for m in pat.finditer(line):
            tok = m.group(1).split()[0].rstrip(".,:;)")
            if any(ch in tok for ch in "*<>?$~={}") or tok.startswith("/") or "://" in tok:
                continue
            if not tok.startswith(PREFIXES) or tok in EXTERNAL_PATHS:
                continue
            if not any((sb / tok).exists() for sb in search_bases):
                errors.append(f"{md.relative_to(root)}:{lineno}: missing claimed path `{tok}`")

# Structural consistency checks
desk_agents = (root / "desktop/AGENTS.md").read_text()
desk_readme = (root / "desktop/rust/README.md").read_text()
for crate_dir in sorted((root / "desktop/rust/crates").iterdir()):
    if crate_dir.is_dir():
        cname = crate_dir.name
        if cname not in desk_agents:
            errors.append(f"desktop/AGENTS.md: missing workspace crate `{cname}`")
        if cname not in desk_readme:
            errors.append(f"desktop/rust/README.md: missing workspace crate `{cname}`")

store_rs = (root / "desktop/rust/crates/hayato-theme/src/store.rs").read_text()
m_surf = re.search(r"pub const SURFACES:\s*\[Surface;\s*(\d+)\]", store_rs)
if m_surf:
    n_surf = m_surf.group(1)
    if f"{n_surf} surface configs" not in desk_agents:
        errors.append(f"desktop/AGENTS.md: expected `{n_surf} surface configs` (matches store.rs)")

doc_chapters = sorted((root / "desktop/uis/sway/files/usr/share/doc/hayato").glob("[0-9][0-9]-*.md"))
if doc_chapters:
    last_num = doc_chapters[-1].name[:2]
    if f"`01`–`{last_num}`" not in desk_agents and f"`01`-`{last_num}`" not in desk_agents:
        errors.append(f"desktop/AGENTS.md: manual range does not end at `01`–`{last_num}`")

series = [
    ln.strip()
    for ln in (root / "devices/kernels/mediatek-mt81/patches/series").read_text().splitlines()
    if ln.strip() and not ln.strip().startswith("#")
]
dev_agents = (root / "devices/AGENTS.md").read_text()
if f"currently {len(series)}" not in dev_agents:
    errors.append(f"devices/AGENTS.md: expected `currently {len(series)}` mediatek-mt81 patches")

if errors:
    for err in errors:
        print(f"error: {err}", file=sys.stderr)
    sys.exit(1)

print("AGENTS.md path and count checks passed.")
PY

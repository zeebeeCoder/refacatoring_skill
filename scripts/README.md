# Scripts

Deterministic, read-only, stdlib-only drivers. Safe to run on any checkout, CI-friendly, no LLM in the loop.

## Inventory

| Script | What it does | Status |
|---|---|---|
| `verify-setup.sh` | **Preflight check** — run first in a fresh project. Verifies lizard, node, coverage file exists + Istanbul-shaped + fresh, shows spot-check coverage rows. | ✅ |
| `run-crap.sh` + `crap.mjs` | CRAP audit — CC × (1-coverage)³ + CC, per function. | ✅ |
| `long-functions.sh` + `long-functions.mjs` | Rank by `nloc × cc × churn` (with churn-dead fallback). Includes `top_files_by_size` for the "this file is too big" signal. | ✅ |
| `duplication.sh` | Structural duplication via `jscpd`. Warns loudly on single-file input. | ✅ |
| `coupling.sh` + `coupling.mjs` | Shotgun Surgery + Divergent Change from git history. | ✅ |
| `ci-crap-gate.sh` | CI gate with ratchet baseline. | 🚧 sketch in `diagnostics/crap.md` |

## Dependencies

| Script | Needs |
|---|---|
| `run-crap.sh` | `lizard` (`pip install lizard`), `node ≥ 18` |
| `long-functions.sh` | `lizard`, `git` (optional — churn defaults to 1), `node ≥ 18` |
| `duplication.sh` | `npx` (auto-fetches `jscpd`), `node ≥ 18` |
| `coupling.sh` | `git`, `node ≥ 18` |

Optional: `scc` for the CRAP prefilter on huge repos.

## Conventions

- **Run from the repo root.** All scripts resolve `--source` relative to CWD; running from elsewhere works but error messages are more helpful when paths are repo-relative.
- All scripts take named args (`--source`, `--out`, etc.). No positional magic.
- All scripts write JSON to stdout by default; `--out PATH` redirects to file.
- Exit codes: `0` success, `2` bad args, `127` missing dependency.
- `.mjs` files are pure Node, no package.json, no imports outside stdlib. You can copy them anywhere and they work.
- `.sh` files use `set -euo pipefail` and log progress to stderr (stdout stays clean JSON).

## Output schema conventions

Every report has:

```json
{
  "scan":   { "generated_at": "...", "source_root": "...", "..._count": N },
  "candidates": [ ... ],        // or shotgun_surgery + divergent_change for coupling
  "summary_..._": { ... }       // optional per-tier or per-quadrant rollup
}
```

Each candidate has `id`, `file`, `lines` (or `sites[]` for pair diagnostics), `metrics`, and `patterns[]` or equivalent classification.

## Testing

Smoke-test against a known-large file before shipping:

```bash
F=/path/to/some/large.ts
bash scripts/run-crap.sh       --source "$F"   2>/dev/null | head -20
bash scripts/long-functions.sh --source "$F"   2>/dev/null | head -20
bash scripts/duplication.sh    --source src/   2>/dev/null | head -20
bash scripts/coupling.sh       --repo . --since "3 months ago" 2>/dev/null | head -20
```

## Adding a new script

1. Name it `scripts/<diagnostic>.{sh,mjs}`.
2. Match the JSON schema above.
3. Document in this README.
4. Wire it from the matching `diagnostics/<name>.md`.

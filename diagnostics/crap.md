# Diagnostic: CRAP Audit

**Signal:** cyclomatic complexity × lack of test coverage.
**What it finds:** functions that are both tangled *and* untested — i.e., the ones most likely to hurt you on the next change.

## The formula

```
CRAP(m) = CC(m)² × (1 − coverage(m)/100)³ + CC(m)
```

- A function is considered **CRAPpy at score ≥ 30** (canonical crap4j cutoff).
- At **CC ≥ 30** no amount of coverage gets the score below 30 — testing harder is a dead end. Refactor is mandatory.

## Tool stack

| Layer | Tool | Notes |
|---|---|---|
| Per-function CC | **`lizard`** | Polyglot (TS/JS/Python/Go/Java/Rust/C#/C++/Swift/Kotlin/Ruby/PHP/Lua/Scala). `pip install lizard`. 52ms on a 1.8k-line TS file. |
| Coverage | **Istanbul JSON** | `coverage/coverage-final.json` from Jest (`--coverageReporters=json`) or Vitest with `--coverage.provider=istanbul`. |
| Joiner | **`scripts/crap.mjs`** | Reads both, emits ranked JSON with CRAP + quadrant. |

> **Why lizard and not scc/tokei/ts-complex.** scc and tokei only give file-level complexity heuristics — useless for joining against per-function coverage. `ts-complex` has no CLI binary. `crap-score` on npm works but pulls in NestJS and has no significant advantage over a 60-line joiner.

## Run the audit

> **First time in this project?** If coverage isn't configured yet, read [../setup/coverage.md](../setup/coverage.md) first — it walks through Vitest, Jest, and Mocha+nyc setup, including the subtle `all: true` / `collectCoverageFrom` flag that makes untested files actually show up in CRAP.

```bash
# 1. Generate Istanbul coverage (required for real CRAP)
npx vitest run --coverage        # Vitest (with @vitest/coverage-istanbul)
npx jest --coverage --coverageReporters=json    # Jest
npx nyc mocha                    # Mocha

# 2. Run the audit
bash scripts/run-crap.sh --source src/ [--coverage path/to/coverage-final.json] [--out crap.json]
```

`--coverage` is auto-detected by walking up from `--source` looking for `coverage/coverage-final.json`. If not found, the script:
- Detects your test framework from the nearest `package.json` (Vitest / Jest / Mocha).
- Prints the exact command you need to run.
- Emits a **structured warning** in the JSON output (`scan.warnings[]`) so downstream consumers know the scores are degraded.
- Runs anyway — all functions treated as 0% covered, ranking driven by CC alone. Scores are upper-bound estimates, not truth.

The script also warns when the coverage file is **stale** (source modified after the last coverage run).

## Pre-filter for large repos (optional)

On monorepos with 1000+ files, skip lizard on files that can't possibly be CRAPpy:

```bash
scc --by-file --format json src/ \
  | jq -r '.[].Files[] | select(.Complexity >= 50 or .Code >= 200) | .Location' \
  > hot-files.txt

lizard --csv $(cat hot-files.txt) > cc.csv
```

`scc` does 500 files in <50ms; it's a cheap funnel before lizard's ~50ms-per-file cost.

## Output schema (`crap-report.json`)

```json
{
  "scan": {
    "generated_at": "2026-04-24T17:30:00Z",
    "source_root": "src/",
    "files_analyzed": 142,
    "functions_analyzed": 1873,
    "flagged_count": 17,
    "thresholds": { "crap_bad": 30, "cc_irredeemable": 30 },
    "coverage": {
      "mode": "measured",
      "files_in_coverage_report": 142,
      "functions_with_measured_coverage": 1840,
      "functions_with_measured_coverage_pct": 98
    },
    "warnings": []
  },
  "candidates": [
    {
      "id": "CRAP-001",
      "file": "src/services/oracle/oracle-harness-v2.ts",
      "function": "onTurn",
      "lines": "1392-1714",
      "metrics": {
        "cc": 35,
        "nloc": 153,
        "params": 4,
        "coverage_pct": 12.0,
        "crap": 1084.4
      },
      "quadrant": "A",
      "quadrant_name": "Minefield",
      "patterns": ["Nested Conditionals", "Parameter Bloat", "Loop Complexity"],
      "notes": "CC ≥ 30 — irredeemable by coverage alone. Must decompose."
    }
  ],
  "summary_by_quadrant": {
    "A_minefield":      { "count": 7,  "action": "refactor first, then test decomposed pieces" },
    "B_fragile_fortress": { "count": 3, "action": "refactor with existing tests as harness" },
    "C_dark_corner":    { "count": 41, "action": "add targeted tests, no refactor needed" },
    "D_healthy":        { "count": 1822, "action": "none" }
  }
}
```

## Pattern tags emitted by `crap.mjs`

Heuristic, derived from lizard metrics. Use these to route a flagged function to a prescription (see [../SKILL.md](../SKILL.md)'s pattern table).

| Tag | Trigger | Meaning |
|---|---|---|
| `Nested Conditionals` | CC ≥ 15 | Logic tree is deep; candidate for guard clauses / decompose conditional. |
| `Parameter Bloat` | params ≥ 4 | Call sites are hard to read; candidate for Parameter Object. |
| `Long Body` | nloc ≥ 80 | Function exceeds working-memory capacity; candidate for Extract Function. |
| `Dense Logic` | tokens / nloc > 8 | Compact expressions, high symbol density per line — often hides intent. |
| **`Irredeemable by coverage`** | **CC ≥ 30** | **Critical flag.** No amount of test coverage drops CRAP below 30 at this CC. Testing harder is a dead end — the function *must* be decomposed. Don't prescribe "add tests" for anything carrying this tag; prescribe Extract Function + a preparatory refactor first. See [../references/quadrants.md](../references/quadrants.md). |

## Quadrant classification (performed by the joiner)

| Q | CC | Coverage | Meaning | Prescription strategy |
|---|---|---|---|---|
| **A — Minefield**        | > 10  | < 50% | Complex + untested. Top priority. | Characterization tests at the seam → refactor → unit tests per decomposed piece. See [../references/quadrants.md](../references/quadrants.md). |
| **B — Fragile fortress** | > 10  | ≥ 50% | Tests lock in complexity. | Refactor under the existing tests as harness. |
| **C — Dark corner**      | ≤ 10  | < 50% | Simple but unverified. | Add tests. No refactor. |
| **D — Healthy**          | ≤ 10  | ≥ 50% | Fine. | None. |

Full quadrant framing (especially the "refactor-first-or-tests-first" nuance) lives in [../references/quadrants.md](../references/quadrants.md).

## Ranking & reporting

Present the flagged list **sorted by CRAP descending**. Use this diagnosis table format:

```
| # | file : function         | CC | cov% | CRAP  | Q |
|---|-------------------------|----|------|-------|---|
| 1 | oracle.ts :: onTurn     | 35 |  12  | 1084  | A |
| 2 | oracle.ts :: handleChart | 32 |  18  |  700  | A |
```

Then **pause**. Let the user narrow scope (`"only src/billing"`, `"skip tests"`) before moving to Phase 2 prescriptions.

## Anti-patterns when reporting CRAP

- **Don't recommend tests for a Quadrant A minefield.** You'd lock in the mess.
- **Don't recommend refactors for a Quadrant C dark corner.** Tests are cheaper.
- **Don't project a "CRAP score after refactor."** You control CC and coverage targets; CRAP is derived. State targets (`Target: CC ≤ 6, coverage ≥ 80%`), not predictions.
- **Don't bulk-flag files > 100 lines as CRAPpy.** The metric is per-function, not per-file.
- **Don't trust scores when `scan.coverage.mode === "missing"` or `functions_with_measured_coverage_pct < 50`.** Always check `scan.warnings[]` first. In degraded mode, CRAP collapses to a CC ranking — useful as a rough order but not a risk assessment.

## CI gate (optional)

Fail CI when **new** CRAPpy functions are introduced — don't try to fail on absolute count in an existing codebase:

```bash
# scripts/ci-crap-gate.sh
bash scripts/run-crap.sh --source src/ --coverage coverage/coverage-final.json --out crap-now.json

node -e "
  const now = require('./crap-now.json');
  const baseline = require('./.crap-baseline.json');
  const bad = now.candidates.filter(c => c.metrics.crap >= 30).length;
  if (bad > baseline.bad_count) {
    console.error('CRAP gate: ' + bad + ' CRAPpy fns (baseline ' + baseline.bad_count + ')');
    process.exit(1);
  }
"
```

Commit `.crap-baseline.json` and ratchet it down as refactors land.

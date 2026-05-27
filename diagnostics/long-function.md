# Diagnostic: Long Functions

**Signal:** `nloc × CC × git-churn` — a 10-line function with nesting depth 4 in a hot file beats a 40-line linear function nobody has touched in years.

**What it finds:** functions that are long *and* tangled *and* actively changing — the highest-ROI decomposition targets.

## When to use this lens

- You don't have test coverage data (so CRAP degrades to noise).
- You want a **churn-weighted** view — "what is expensive to maintain?"
- You're **onboarding** to unfamiliar or agent-generated code and want to find the load-bearing functions fast.

Often run **both** CRAP and long-functions and intersect the flagged sets.

## Run it

```bash
bash scripts/long-functions.sh --source src/ [--since "6 months ago"] [--out long.json]
```

Output is JSON — see schema below.

## Formula & thresholds

```
priority = (nloc × cc × churn) / 100
```

| Tier | Trigger |
|---|---|
| **CRITICAL** | priority > 50 OR nloc > 30 |
| **HIGH**     | priority > 20 OR nloc > 15 |
| **MEDIUM**   | priority > 10 OR nloc > 6  |

`churn` = commits touching the file in the `--since` window (default 6 months). In non-git trees, churn defaults to `1` so the rank collapses to `nloc × cc / 100`.

## Output schema

```json
{
  "scan": {
    "source_root": "src/",
    "files_analyzed": 142,
    "functions_analyzed": 1873,
    "flagged_count": 47,
    "formula": "priority = (nloc × cc × churn) / 100"
  },
  "candidates": [
    {
      "id": "LONG-001",
      "file": "services/oracle/oracle-harness-v2.ts",
      "function": "onTurn",
      "lines": "1392-1714",
      "metrics": { "nloc": 153, "cc": 35, "params": 4, "churn": 23, "priority": 1229 },
      "tier": "CRITICAL",
      "patterns": ["Nested Conditionals", "Parameter Bloat", "Long Body"]
    }
  ],
  "summary_by_tier": { "CRITICAL": 7, "HIGH": 14, "MEDIUM": 26, "LOW": 1826 }
}
```

## Pattern tags

Heuristic, derived from lizard metrics alone (no AST pass):

| Tag | Trigger |
|---|---|
| `Nested Conditionals` | CC ≥ 15 |
| `Parameter Bloat`     | params ≥ 4 |
| `Long Body`           | nloc ≥ 80 |
| `Dense Logic`         | tokens / nloc > 8 |

Tags that require source inspection (`Comment Dense`, `Switch Abuse`, `Scattered Logic`, `Deep Entanglement`) are **not** auto-detected — open the flagged function and classify by eye, then pick the matching prescription from [../SKILL.md](../SKILL.md)'s pattern table.

## Execution order when multiple patterns apply

When a function has several smells, attack in this order (each step makes the next cheaper):

1. **Scattered Logic** → Slide Statements (groups code for extraction)
2. **Variable Clutter** → Replace Temp with Query (shrinks param list)
3. **Nested Conditionals** / **Switch Abuse** → flatten
4. **Loop Complexity** → Split Loop
5. **Comment Dense** → Extract at comment boundaries (usually trivial by this point)

See [../prescriptions/](../prescriptions/).

## Interpreting for learning

When reading agent-generated code, the long-function list is a **map of what the agent thought was one operation**. A 150-line function is the agent's unit of reasoning. Decomposing it is how you reverse-engineer the subtasks the agent bundled together, surfacing the implicit steps in the domain.

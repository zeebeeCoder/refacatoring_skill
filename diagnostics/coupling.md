# Diagnostic: Coupling (Shotgun Surgery & Divergent Change)

Two opposite coupling smells, both visible in git history.

| Smell | Signal | Meaning | Fix direction |
|---|---|---|---|
| **Shotgun Surgery** | many files consistently change together | one logical concept is scattered | **consolidate** |
| **Divergent Change** | one file touched for many different reasons | one location holds many concepts | **separate** |

## When to use this lens

- Finding **implicit domain aggregates** — files that always change together are the real shape of the domain, regardless of the folder hierarchy.
- Onboarding to an unfamiliar codebase — shotgun clusters reveal the concepts nobody named.
- Noticing architectural rot — divergent-change files become god-objects if left alone.

## Run it

```bash
bash scripts/coupling.sh --repo . [--since "6 months ago"] [--pathspec "src/**"] [--out coupling.json]
```

Uses `git log` over the `--since` window. No LLM, no AST — pure history analysis.

## How the detection works

### Shotgun Surgery
A file is flagged when **≥ 3 distinct other files co-changed with it ≥ 3 times each** in the window. The report ranks candidates by total co-change volume.

### Divergent Change
A file is flagged when its commits fall into **≥ 3 distinct topics** with **≥ 2 commits per topic**. Topics are extracted from commit subjects:
- **Conventional commits** → the scope: `feat(auth): ...` → topic `auth`.
- **No scope, has type** → the type: `refactor: ...` → topic `refactor`.
- **Freeform** → the first two words of the subject, lowercased.

## Output schema

```json
{
  "scan": {
    "source_root": "/path/to/repo",
    "commits_analyzed": 388,
    "files_touched": 412,
    "shotgun_candidates": 17,
    "divergent_candidates": 8
  },
  "shotgun_surgery": [
    {
      "id": "SHOT-001",
      "file": "src/routes/love-v2/turn-runner.ts",
      "total_co_changes": 214,
      "partner_count": 12,
      "top_partners": [
        { "file": "src/services/oracle/oracle-harness-v2.ts", "co_changes": 28 },
        { "file": "src/routes/love-v2/turn-envelope.ts",       "co_changes": 22 }
      ]
    }
  ],
  "divergent_change": [
    {
      "id": "DIV-001",
      "file": "src/routes/love-v2/turn-runner.ts",
      "total_commits": 52,
      "distinct_topics": 7,
      "top_topics": [
        { "topic": "love",        "commits": 15 },
        { "topic": "scoring",     "commits": 9  },
        { "topic": "daily-card",  "commits": 8  }
      ]
    }
  ]
}
```

A file can appear in **both** lists — that's a god object in progress.

## Prescription map

### Shotgun Surgery → consolidate
The concept is scattered; pull it together.
- [../prescriptions/move-function.md](../prescriptions/move-function.md)
- [../prescriptions/combine-into-class.md](../prescriptions/combine-into-class.md)

### Divergent Change → separate
Too many concerns in one place; split them.
- [../prescriptions/extract-class.md](../prescriptions/extract-class.md)
- [../prescriptions/split-phase.md](../prescriptions/split-phase.md)

## Tuning

| Problem | Adjustment |
|---|---|
| Too many shotgun hits | widen `--since`, require stronger co-change (edit `coupling.mjs` constants) |
| Noisy divergent-change | use conventional commits; without them, topic extraction falls back to word-heuristic and gets fuzzy |
| Files show up with weird relative paths | `--pathspec` to scope, or run from within the repo root |

## Interpreting for learning

The shotgun clusters are your **implicit domain graph**. A well-architected codebase's co-change graph matches its folder structure. When they diverge — when `billing/invoice.ts`, `auth/middleware.ts`, and `utils/date.ts` always change together — that triad is a real concept hiding in three places. Your job is to give it a name.

For agent-generated code, this is especially useful: agents often scatter a concept across files because they generate one file at a time and never revisit the group. The coupling diagnostic surfaces those missed aggregations.

## Limitations

- Depends on commit hygiene. A repo with "misc fixes" as 40% of subjects will have unreliable divergent-change signals.
- Noisy on files that *should* co-change (schema + generated types, component + style file). Review the top-partners list before acting — not every co-change is coupling rot.
- Doesn't detect coupling *inside* a single file (that's what CRAP and long-functions are for).

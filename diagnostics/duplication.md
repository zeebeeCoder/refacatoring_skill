# Diagnostic: Duplication

**Signal:** structurally similar code blocks across the source tree.

**What it finds:** Extract-Function candidates — and often, missing abstractions (when two distant files share a block, there's usually a concept neither of them named).

## When to use this lens

- Looking for easy wins before a larger refactor.
- Suspect an agent wrote similar logic twice because it couldn't see both sites.
- Code review — duplicate blocks are often where the real design decision lives.

## Run it

```bash
bash scripts/duplication.sh --source src/ [--min-lines 5] [--min-tokens 50] [--out dup.json]
```

Uses `jscpd` under the hood. Tune with:
- `--min-lines` (default 5) — shortest duplicate to report.
- `--min-tokens` (default 50) — smallest token count; raises the noise floor.

## Output schema

```json
{
  "scan": {
    "source_root": "src/",
    "files_analyzed": 142,
    "duplicates_found": 17,
    "thresholds": { "min_lines": 5, "min_tokens": 50 }
  },
  "candidates": [
    {
      "id": "DUP-001",
      "sites": [
        { "file": "services/a.ts", "lines": "82-102" },
        { "file": "services/b.ts", "lines": "108-128" }
      ],
      "metrics": { "lines": 21, "tokens": 0 },
      "priority": 21,
      "fragment": "(birth: BirthInput | null): Partial<SessionDeposit>\n  if (!birth) return {};\n..."
    }
  ]
}
```

> **Note on `tokens: 0`.** jscpd's per-duplicate output often reports 0 tokens even when min-tokens triggered the match — a known quirk of jscpd's JSON reporter. Priority falls back to line count.

## Pattern-to-prescription

| Shape of the duplicate | Prescription |
|---|---|
| Identical block, same types | [../prescriptions/extract-function.md](../prescriptions/extract-function.md) |
| Same shape, differs by a boolean | [../prescriptions/replace-boolean-flag.md](../prescriptions/replace-boolean-flag.md) first |
| Same shape, differs by a type tag | [../prescriptions/polymorphism.md](../prescriptions/polymorphism.md) |
| Surrounded by unrelated statements | [../prescriptions/slide-statements.md](../prescriptions/slide-statements.md) first, then Extract |

## Interpreting for learning

Duplicates in agent-generated code usually mark **places where the agent failed to form a concept**. The two sites got the same logic because they served similar purposes but neither was abstracted. When you extract that function, the name you give it is the concept the agent missed — and that concept is usually something your domain vocabulary already has a word for.

Use this diagnostic during onboarding: duplicates are the **vocabulary gaps** in the codebase.

## Limitations

- Only detects **structural** duplication (Type-1 and Type-2 with jscpd's default config). Conceptual duplication — same idea, different expression — needs human eyes.
- Noisy on boilerplate: imports, similar test setup, config objects. Raise `--min-lines` or exclude test files with jscpd's `--ignore` if needed.

# Prescriptions

One file per refactoring pattern. Each file:

- **When to use** — the diagnostic signal or pattern tag that triggers it.
- **Effect on CC** — what it does to the complexity number (usually drops host CC, moves branches into smaller functions).
- **Before/after example** — minimal, TS-flavored.
- **Steps** — concrete sequence, small enough that every step is testable.
- **Calls into** — the mechanics file (`../references/mechanics.md`) for the underlying algorithm.

## Pattern index

Filled:
- _(none yet — scaffolding stage)_

To port from `~/.claude/skills/refactoring.bak/`:
- `extract-function.md` — from `MECHANICS.md`.
- `guard-clauses.md` — nested-conditional flattening (Pattern 3 in `ATTACKING_LONG_FUNCTIONS.md`).
- `polymorphism.md` — switch/enum dispatch (Pattern 4).
- `replace-temp-with-query.md` — variable clutter fix (Pattern 2).
- `slide-statements.md` — scattered logic fix (Pattern 6).
- `pipeline-over-loop.md` — loop complexity fix (Pattern 5).
- `parameter-object.md` — parameter bloat fix (Pattern 7).
- `split-by-responsibility.md` — `handle*`/`process*` that decides + acts.
- `decompose-conditional.md` — compound boolean predicates.
- `replace-boolean-flag.md` — boolean param splits into two functions.
- `move-function.md` — Shotgun Surgery consolidation.
- `combine-into-class.md` — related free functions → class.
- `extract-class.md` — Divergent Change separation.
- `split-phase.md` — sequential pipeline separation.

Each pattern file should be ≤ 60 lines. Keep it tight: pattern, when, before, after, steps, exit criteria.

## Why one file per pattern, not one big playbook

- The SKILL.md router points at *exactly one* prescription file based on a diagnostic tag. Smaller files = less noise in the working context.
- Patterns evolve independently — editing `guard-clauses.md` shouldn't force re-reading the other 13.
- Easy to delete or replace a pattern file when you learn a better approach.

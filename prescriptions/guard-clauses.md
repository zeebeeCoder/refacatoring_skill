# Prescription: Replace Nested Conditionals with Guard Clauses

**Trigger:** `Nested Conditionals` tag (CC ≥ 15), or any pyramid of `if (a) { if (b) { if (c) { ... } } }`.

**Effect on CC:** Branch count is unchanged; but each branch becomes a top-level early return, so each path can be reasoned about — and tested — in isolation.

**Calls into:** [../references/mechanics.md](../references/mechanics.md) for the behavior-preservation discipline (pin with a characterization test first, commit after each flip).

## Before / After

```ts
// before — CC 5, cognitive nesting depth 3
function charge(u: User) {
  if (u.active) {
    if (!u.suspended) {
      if (u.balance > 0) {
        return doCharge(u);
      }
    }
  }
  return null;
}

// after — CC 5 (same), depth 1
function charge(u: User) {
  if (!u.active)      return null;
  if (u.suspended)    return null;
  if (u.balance <= 0) return null;
  return doCharge(u);
}
```

CC looks identical — and it is. The win isn't fewer branches; it's that each branch is now a **flat, named precondition** the reader can skim. When you extract from the body next, you extract from a linear happy path, not a pyramid.

## Steps

1. **Pin a test at the seam.** Call `charge(...)` once per outcome (returns non-null, each null path). Check these tests pass.
2. **Flip one branch at a time, innermost outward.** Invert the condition, make it an early return, unindent the rest. Test. Commit.
3. **Flip the next outer branch.** Test. Commit.
4. **Stop when the happy path is flat.** Don't flip the final return — that's your outcome.

Order matters: flip **innermost first**. Flipping outer branches first corrupts the behavior because the inner branches still expect the outer condition to be true.

## When this is the right pattern

- 3+ levels of nesting on the happy path.
- Each nested condition is an *independent* precondition (not a compound predicate).
- The final `return null` / error is a single fallthrough.

## When a different pattern fits better

| Symptom | Use instead |
|---|---|
| One compound condition: `if (a && b && c)` | [decompose-conditional.md](decompose-conditional.md) — name the sub-predicates |
| `switch`/`if` chain dispatching on a type | [polymorphism.md](polymorphism.md) |
| Each branch has a substantial body | guard-clauses first to flatten, then [extract-function.md](extract-function.md) per branch |
| The branches *do* different things rather than just short-circuit | [split-by-responsibility.md](split-by-responsibility.md) |

## Common mistake

Collapsing multiple guards into one compound condition when refactoring:

```ts
// avoid — re-creates the old problem
if (!u.active || u.suspended || u.balance <= 0) return null;
```

The point of separate guards is that each is a **named reason** the call can't proceed. Debuggers, logs, and readers all benefit from one guard per precondition. Only merge if the conditions genuinely form one concept.

## Exit criteria

- [ ] Happy path is top-level (indent depth 1).
- [ ] Each guard handles one precondition.
- [ ] Characterization tests still pass.
- [ ] Commits tell a story: one commit per flipped guard.

# CRAP Quadrants & the Tests-First Rule

The CRAP score alone tells you *how bad*. The quadrant tells you *what to do about it*. And the "tests-first vs. refactor-first" question has a specific answer that most people get wrong — including an earlier draft of this skill.

## The four quadrants

| Q | CC | Coverage | Meaning |
|---|---|---|---|
| **A — Minefield**         | > 10 | < 50% | Complex *and* untested. Highest priority. |
| **B — Fragile fortress**  | > 10 | ≥ 50% | Tests exist but lock in tangled shape. |
| **C — Dark corner**       | ≤ 10 | < 50% | Simple but unverified. Cheap to fix. |
| **D — Healthy**           | ≤ 10 | ≥ 50% | Leave it alone. |

Additionally: **CC ≥ 30 is irredeemable by coverage** — no coverage percentage drops CRAP below 30. Testing harder is a dead end. Only decomposition works.

## The tests-first rule (and its narrow exception)

**Default, always: characterization tests first, refactor under the net.** This is Fowler's position and the safe path. You do not restructure code without a safety net that tells you the instant behavior changes. Quadrant A's low coverage doesn't change this — it *intensifies* it.

```
┌─ Default path (safe, Fowler) ─┐
│                               │
│  1. Pin behavior with         │
│     characterization tests    │
│     at the nearest stable     │
│     seam                      │
│  2. Refactor under that net   │
│  3. Add fine-grained unit     │
│     tests against the         │
│     decomposed pieces         │
└───────────────────────────────┘
```

### The exception — and why it's narrow

There is one scenario where "more tests first" is *counterproductive*: when the existing tests are pinned to **implementation details of the mess** (internal mocks, private call order, intermediate data shapes), writing *more* such tests locks in the exact shape you want to destroy. Every refactor then breaks the tests, forcing you to rewrite tests and code simultaneously — the worst of both worlds.

The answer is **not** "skip tests, just refactor." The answer is **raise the seam**:

```
┌─ Minefield with brittle internal tests ─┐
│                                         │
│  1. Identify a stable boundary one      │
│     level up from the mess (public      │
│     API, HTTP handler, CLI entry,       │
│     store action, queue consumer).      │
│  2. Write characterization tests        │
│     AT THAT BOUNDARY — input → output,  │
│     no mocks of internals.              │
│  3. Refactor under that boundary net.   │
│     The brittle internal tests may      │
│     break; that's fine — delete them.   │
│  4. Add new unit tests against the      │
│     decomposed pieces.                  │
└─────────────────────────────────────────┘
```

You are always refactoring under *some* net. Never "just refactor with nothing."

## Prescription strategy by quadrant

| Quadrant | Strategy | Why |
|---|---|---|
| **A (Minefield)** | Characterization tests at the seam → refactor → unit tests per piece | Low coverage means you *must* build the net before moving. Refactor without tests is reckless. Internal-level tests are a trap — go one boundary up. |
| **B (Fragile fortress)** | Refactor with existing tests as harness; expect some to need updating | The safety net is already there. High coverage means you can move quickly; some tests will change because they were coupled to the old shape. |
| **C (Dark corner)** | Add targeted tests. No refactor. | Simple code doesn't need restructuring; it needs verification. Cheapest wins. |
| **D (Healthy)** | None. | Don't touch working code. |

## "Test first" vs. "test net first" — don't confuse them

- **Test-Driven Development (TDD)** = write a failing test for a new feature, then code. That's green-field.
- **Characterization testing for refactor** = pin the *current* behavior (bugs and all) so the refactor provably preserves it. That's brown-field. Fowler: *Refactoring*, Ch. 4.

For a CRAP-A function you're about to restructure, you want the **characterization** flavor. The test asserts what the code *does today*, not what it *should do*. If the code has a bug, the test documents the bug; fixing the bug is a *separate* step, done after the refactor, with its own test.

## Quadrant vs. priority

CRAP score is the priority ranking *within* a quadrant. Across quadrants, priority is:

1. **Quadrant A, CC ≥ 30** — irredeemable minefields, biggest risk.
2. **Quadrant A, CC 10–29** — regular minefields.
3. **Quadrant B, CC ≥ 30** — irredeemable fortresses; tests won't save you here either.
4. **Quadrant B, CC 10–29** — lower priority; they're already tested, refactor is opportunistic.
5. **Quadrant C** — only if the function is on a critical path.
6. **Quadrant D** — never.

A Quadrant B function at CC 12 is probably fine to leave for a month. A Quadrant A function at CC 25 is a landmine you're stepping near on every change to that file.

## What "the seam" means concretely (TS/Node examples)

| Code shape | Stable seam for characterization |
|---|---|
| Express/Fastify handler | The HTTP request → response boundary (supertest). |
| Queue consumer | The message → side-effects boundary (inject fake publisher). |
| Redux/Zustand action | Action dispatch → state snapshot. |
| Pure computation in a class | Public method input → return value. |
| React component with hooks | Render + user event → visible output (testing-library). |
| CLI command | `argv` + stdin → `exitCode` + stdout + stdout-written-files. |

If you can't find a stable seam within one level up, that's its own diagnosis: the module has no clear public surface. Decompose *the surface* first via [../prescriptions/extract-class.md](../prescriptions/extract-class.md) or [../prescriptions/split-phase.md](../prescriptions/split-phase.md), then come back.

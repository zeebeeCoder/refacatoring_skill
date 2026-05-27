# Refactoring Mechanics (Fowler's small steps)

The universal algorithm that every prescription in this skill ultimately calls into.

## Core principles

1. **Behavior preservation.** Observable behavior does not change. If outputs differ for any input, it's not a refactor — it's a change.
2. **Safety net first.** Never edit without a test that tells you the instant behavior changes. See [quadrants.md](quadrants.md) for the tests-first rule.
3. **Small steps.** One refactoring at a time. Compile and test after each step. If tests fail, revert — your step was too big.
4. **Commit often.** Each passing step is a commit. A refactor PR with 12 small commits is easier to review than one with a single massive diff.

## The 5-step Extract Function algorithm

### 1. Scope scan
Identify variables used inside the fragment that are declared outside it. Flag any that are **modified** inside.
- **None modified** → parameters only (→ step 2)
- **One modified** → return it
- **Multiple modified** → STOP. Apply `Split Variable` first.

### 2. Create target
New function with an **intention-revealing name**. Describe *what*, not *how*. Mine comments near the code for domain vocabulary.
- Good: `calculateShippingCost(weight, region)`
- Bad: `processWeight(w, r)`

### 3. Parameterize
Add a parameter for each external-but-used variable. Keep original names. Leave fragment-local vars as local `const`.

### 4. Replace & call
Remove the original fragment. Replace with a call. If a variable was modified, assign from the return.

### 5. Find other duplicates
`grep` for the same pattern elsewhere. Replace, test, commit. Each replacement is its own commit.

## After each step

```
  compile → run tests → green? commit : revert and split the step
```

No exceptions. "I'll just do one more thing before testing" is how refactors become rewrites.

## When the code isn't ready

Before Extract Function works cleanly, sometimes you need a **preparatory refactor**:

| Blocker | Preparatory refactor | When you know it's needed |
|---|---|---|
| Related code interleaved with unrelated | **Slide Statements** | The block you want has foreign statements in it |
| 4+ temp variables fighting for air | **Replace Temp with Query** | Extract would need 4+ params |
| One variable serving two purposes | **Split Variable** | Step 1 flags "multiple modified" |
| Complex branch predicate | **Decompose Conditional** | The predicate itself is compound |
| Multi-purpose loop | **Split Loop** | Loop body has 2+ unrelated aggregations |

Each has its own prescription file. Apply preparatory refactor, test, commit — *then* return to Extract Function.

## Naming guidelines

| Bad (how) | Good (what) |
|---|---|
| `loopThroughItems` | `calculateTotal` |
| `checkIfGreaterThan` | `isEligibleForDiscount` |
| `addTaxAndShipping` | `calculateFinalPrice` |
| `doValidation` | `validateOrderData` |

Sources: nearby comments, the business domain, and "what question does this code answer?"

## When NOT to extract

- Function would be called exactly once and the name would be as long as the body.
- Extraction creates more confusion than clarity (e.g., a 3-line function passed 6 params).
- The code is already self-documenting.
- You're moving complexity around without reducing it — a longer call graph is not always simpler.

The goal is understanding, not a line-count target.

## Safety checklist before marking done

- [ ] All tests green, including the characterization tests written at the seam.
- [ ] No observable behavior changed.
- [ ] Each new function has an intention-revealing name.
- [ ] Parameters are minimal (≤ 3 ideal, ≤ 4 acceptable, ≥ 5 triggers Parameter Object).
- [ ] Duplicates were searched and replaced.
- [ ] CC of the host function actually dropped (re-run lizard).
- [ ] If this project uses GitNexus, `gitnexus_impact` was run on every modified symbol and HIGH/CRITICAL warnings were addressed.

## Commit message convention

One commit per step; the message names the step:

```
refactor(orders): step 1/5 — scope scan for extracting calculateShippingCost
refactor(orders): step 2/5 — create calculateShippingCost
refactor(orders): step 3/5 — parameterize with weight
refactor(orders): step 4/5 — swap call site in processOrder
refactor(orders): step 5/5 — dedupe 2 other weight*0.5 sites
```

Small, boring, reversible. That's the win.

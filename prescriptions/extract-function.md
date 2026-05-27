# Prescription: Extract Function

**Trigger:** `Long Body` tag (nloc ≥ 80) without a sharper smell, OR duplicated code across ≥ 2 sites, OR any function where "comments mark sections."

**Effect on CC:** Moves branches out of the host; host drops to the count of extracted calls. Each extracted function has its own (smaller) CC.

**Calls into:** The canonical 5-step algorithm in [../references/mechanics.md](../references/mechanics.md). This file is the *when* and *pattern recognition*; the mechanics file is the *how*.

## Before / After

```ts
// before — host CC 7, 28 lines
function processOrder(o: Order) {
  if (o.items.length === 0) throw new Error('empty');
  let total = 0;
  for (const i of o.items) {
    if (i.discount) total += i.price * (1 - i.discount);
    else total += i.price;
  }
  if (o.customer.tier === 'gold') total *= 0.9;
  else if (o.customer.tier === 'silver') total *= 0.95;
  logger.info('order_processed', { id: o.id, total });
  db.orders.insert({ id: o.id, total });
  return total;
}

// after — host CC 2, 6 lines; subtotal CC 2; tier discount CC 3; persist CC 1
function processOrder(o: Order) {
  if (o.items.length === 0) throw new Error('empty');
  const subtotal = sumItems(o.items);
  const total = applyTierDiscount(subtotal, o.customer.tier);
  persistOrder(o.id, total);
  return total;
}
```

## Steps

1. **Scope scan** (mechanics step 1). Identify each variable used inside the extraction target but declared outside. Flag any that are *modified* — multiple modified vars means STOP, apply Split Variable first.
2. **Name the target** by intent, not implementation. Comments near the code and business vocabulary are your sources. `sumItems` beats `loopThroughItems`.
3. **Create** the function with the identified params.
4. **Replace** the original block with the call. If a variable was modified, assign from return.
5. **Dedupe** — grep for the same pattern elsewhere, replace each occurrence, test, commit per-site.

Test after **every** step. Green → commit. Red → revert (step was too big).

## When this is the right pattern

- Function is long but each section is **linear** (no complex branching to flatten first).
- Comments mark section boundaries — those comments are extraction names.
- You see the same 3–10 line block in multiple functions.

## When a different pattern fits better

| Symptom | Use instead |
|---|---|
| 3+ levels of nested `if` | [guard-clauses.md](guard-clauses.md) — flatten first, then extract |
| `switch` on a type tag with real logic per case | [polymorphism.md](polymorphism.md) — the cases *are* the extractions, with structure |
| 4+ temp variables inside the target | [replace-temp-with-query.md](replace-temp-with-query.md) — shrink the param list first |
| 5+ parameters coming out of extraction | [parameter-object.md](parameter-object.md) — too many extracted params is a smell |
| Related code interleaved with unrelated | [slide-statements.md](slide-statements.md) — regroup first |

## Exit criteria

- [ ] Host function ≤ 6 lines of orchestration.
- [ ] Each extracted function has a single responsibility and intention-revealing name.
- [ ] Host CC dropped (re-run `lizard --csv`).
- [ ] All characterization tests still pass.
- [ ] Each extraction has its own commit.

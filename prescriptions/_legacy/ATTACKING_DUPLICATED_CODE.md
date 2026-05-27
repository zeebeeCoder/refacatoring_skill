# Attacking Duplicated Code

Use this guide when the **duplicate-scout** has identified code duplication that needs to be eliminated.

## The Duplication Problem

Duplicated code creates:
- **Maintenance burden**: Every change requires updating N copies
- **Bug risk**: Missing one copy creates inconsistencies
- **Cognitive load**: Reading duplicates to verify they're identical

**Goal**: Extract the duplicated logic into a single, shared function.

## The Duplication Strategy

### Phase 1: Assess Difficulty (from duplicate-scout report)

The scout provides a `difficulty_score` (1-5):

**Score 1-2 (Low Difficulty)**:
- Exact duplication (copy-paste)
- Same file or module
- Direct extraction → Go to Phase 2

**Score 3 (Medium Difficulty)**:
- Similar but not identical
- Different variable names
- Need alignment before extraction

**Score 4-5 (High Difficulty)**:
- Spans different business contexts
- Tangled with distinct concerns
- Consider domain refactoring first

### Phase 2: Prepare for Extraction

#### Case A: Exact Duplication (Score 1-2)

**What it looks like**:
```javascript
// File: billing.ts
const total = order.price * order.quantity;
const tax = total * TAX_RATE;
return total + tax;

// File: invoice.ts (EXACT COPY)
const total = order.price * order.quantity;
const tax = total * TAX_RATE;
return total + tax;
```

**Action**: Direct extraction (no preparation needed)
1. Read [MECHANICS.md](MECHANICS.md)
2. Extract from one location
3. Replace all duplicates with function call
4. Test after each replacement

---

#### Case B: Similar Duplication (Score 3)

**What it looks like**:
```javascript
// File: billing.ts
const subtotal = order.price * order.quantity;
const taxAmount = subtotal * TAX_RATE;
return subtotal + taxAmount;

// File: invoice.ts (similar but different names)
const basePrice = invoice.price * invoice.quantity;
const tax = basePrice * TAX_RATE;
return basePrice + tax;
```

**Problem**: Different variable names obscure the duplication.

**Action**: **Slide Statements** to align structure
1. Pick one version as the "canonical" structure
2. In other locations, rename variables to match
3. Now duplication is exact
4. Extract using [MECHANICS.md](MECHANICS.md)

**After alignment**:
```javascript
// Both files now use same variable names:
const subtotal = order.price * order.quantity;
const tax = subtotal * TAX_RATE;
return subtotal + tax;
```

Now extract `calculateTotalWithTax(price, quantity)`.

---

#### Case C: Interspersed Duplication (Score 3)

**What it looks like**:
```javascript
// File: billing.ts
const subtotal = order.price * order.quantity;
logEvent("calculating_tax", order.id);  // Unrelated logging
const tax = subtotal * TAX_RATE;
validateTaxRate(TAX_RATE);              // Unrelated validation
return subtotal + tax;

// File: invoice.ts
const subtotal = invoice.price * invoice.quantity;
const tax = subtotal * TAX_RATE;
return subtotal + tax;
```

**Problem**: One version has unrelated code interspersed with the duplicated logic.

**Action**: **Slide Statements** first
1. Move unrelated statements out of the duplicated region
2. Group the duplicated logic contiguously
3. Now duplication is clean
4. Extract using [MECHANICS.md](MECHANICS.md)

**After sliding**:
```javascript
// File: billing.ts (cleaned up)
logEvent("calculating_tax", order.id);
validateTaxRate(TAX_RATE);
const subtotal = order.price * order.quantity;
const tax = subtotal * TAX_RATE;
return subtotal + tax;
```

Now the calculation is clean and identical to invoice.ts.

---

### Phase 3: Extract the Common Function

Once duplication is exact or aligned:

1. **Choose extraction location**:
   - Same module? → Extract to top of file
   - Cross-module? → Extract to shared utility
   - Domain-specific? → Extract to domain service

2. **Apply mechanics**:
   - Follow [MECHANICS.md](MECHANICS.md) 5-step process
   - Name function after the **intent** (what), not the variables (how)

3. **Replace systematically**:
   - Replace one occurrence at a time
   - Test after each replacement
   - Commit after each success

**Example**:
```javascript
// Extracted function (shared utility)
function calculateTotalWithTax(price, quantity) {
  const subtotal = price * quantity;
  const tax = subtotal * TAX_RATE;
  return subtotal + tax;
}

// billing.ts
return calculateTotalWithTax(order.price, order.quantity);

// invoice.ts
return calculateTotalWithTax(invoice.price, invoice.quantity);
```

---

## Special Cases

### Duplication Across Inheritance Hierarchy

**Scout report**: Duplication in subclasses

**What it looks like**:
```javascript
class PremiumCustomer extends Customer {
  applyDiscount(order) {
    const discount = order.total * 0.1;
    return order.total - discount;
  }
}

class GoldCustomer extends Customer {
  applyDiscount(order) {
    const discount = order.total * 0.1;  // DUPLICATE
    return order.total - discount;
  }
}
```

**Action**: Pull up to superclass
1. Extract method in one subclass
2. Test
3. Copy method to superclass
4. Remove from subclasses
5. Test

**Result**:
```javascript
class Customer {
  applyDiscount(order) {
    const discount = order.total * 0.1;
    return order.total - discount;
  }
}
```

---

### Duplication with Different Values (Parameterization)

**Scout report**: Similar logic with different literal values

**What it looks like**:
```javascript
// Premium discount
function applyPremiumDiscount(total) {
  return total * 0.9;  // 10% off
}

// Gold discount
function applyGoldDiscount(total) {
  return total * 0.85; // 15% off
}
```

**Action**: **Parameterize Function**
1. Extract the common structure
2. Replace differing values with parameters
3. Update callers

**Result**:
```javascript
function applyDiscount(total, rate) {
  return total * (1 - rate);
}

// Usage:
applyDiscount(total, 0.10); // Premium
applyDiscount(total, 0.15); // Gold
```

---

## High-Risk Duplication (Score 4-5)

When the scout reports **"High Risk: Logic spans distinct business boundaries"**:

**Problem**: Duplication exists, but the copies serve different business contexts.

**Example**:
```javascript
// billing-service.ts (database layer)
const total = items.reduce((sum, item) => sum + item.price, 0);
db.save({ orderId: order.id, total });

// checkout-ui.tsx (UI layer)
const total = items.reduce((sum, item) => sum + item.price, 0);
setDisplayTotal(total);
```

**Why it's risky**: Extracting `calculateTotal()` couples two different concerns (persistence and display).

**Strategy**:
1. **Extract locally first**: Create `calculateTotal()` but keep it private to each context
2. **Verify independence**: Are the calculations truly identical? Will they evolve together?
3. **If yes, unify**: Move to shared utility
4. **If no, keep separate**: Accept the duplication as incidental, not essential

**When in doubt**: Keep duplication that crosses architectural boundaries (DB/UI, Backend/Frontend) separate unless business logic is truly shared.

---

## Anti-Patterns

### ❌ Don't: Extract with Awkward Parameters

```javascript
// BAD: Too many parameters due to context differences
function processOrder(order, taxRate, shouldLog, shouldValidate, db) {
  if (shouldLog) logEvent("processing", order.id);
  if (shouldValidate) validateOrder(order);
  const total = order.price * order.quantity * (1 + taxRate);
  if (db) db.save(order);
  return total;
}
```

This suggests the duplication isn't true duplication—it's similar code serving different purposes.

### ✅ Do: Extract Only the Pure Logic

```javascript
// GOOD: Extract only the calculation
function calculateTotal(price, quantity, taxRate) {
  return price * quantity * (1 + taxRate);
}

// Keep context-specific logic separate
function processBillingOrder(order) {
  logEvent("processing", order.id);
  const total = calculateTotal(order.price, order.quantity, TAX_RATE);
  db.save({ orderId: order.id, total });
  return total;
}

function processInvoiceOrder(invoice) {
  const total = calculateTotal(invoice.price, invoice.quantity, TAX_RATE);
  return total;
}
```

---

## Success Criteria

After eliminating duplication:
- [ ] Only ONE definition of the logic exists
- [ ] Function name clearly describes intent
- [ ] All original call sites updated
- [ ] All tests pass
- [ ] Future changes only require editing ONE place

---

## When to Stop

Don't extract if:
- Duplication is incidental (same structure, different purpose)
- Extraction creates more complexity than it removes
- The "duplicated" code is likely to evolve differently

**Remember**: The goal is maintainability, not eliminating all similar-looking code.

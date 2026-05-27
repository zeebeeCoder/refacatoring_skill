# Attacking Shotgun Surgery

Use this guide when the **coupling-scout** has identified Shotgun Surgery: a single change requiring edits across many files.

## The Shotgun Surgery Problem

Every time you make ONE logical change, you must:
- Edit MANY different files
- Track scattered changes across the codebase
- Risk missing a critical update

**Result**: Bugs from incomplete changes, maintenance nightmare.

**Goal**: Consolidate scattered logic into a single, cohesive module.

## The Consolidation Strategy

### Phase 1: Understand the Scout Report

The coupling-scout provides:
- **Files affected**: List of files that change together
- **Pattern type**: Feature Scatter, Config Scatter, Type Scatter, Validation Scatter
- **Frequency**: How often this pattern occurs
- **Example commits**: Git evidence of the problem

**High frequency + many files = attack first.**

### Phase 2: Choose Your Consolidation Approach

| Pattern from Scout | Consolidation Approach |
|-------------------|------------------------|
| `Feature Scatter` | Move Function + Combine into Class |
| `Config Scatter` | Move Field + Centralize config |
| `Type Scatter` | Move Type + Use polymorphism |
| `Validation Scatter` | Combine Functions into Class |

---

## Attack Patterns

### Pattern 1: Feature Scatter (Most Common)

**Scout says**: "Feature Scatter" - adding a feature touches many files

**What it looks like**:
```
Adding "rush shipping" requires changes to:
- src/services/order.ts
- src/services/shipping.ts
- src/services/pricing.ts
- src/api/checkout.ts
- src/ui/ShippingOptions.tsx
- src/utils/validation.ts
```

**Strategy**: Consolidate into a single module

**Step 1**: Identify the core concept
- What's the "thing" being scattered? → "Shipping logic"

**Step 2**: Create the target module
```typescript
// NEW: src/services/ShippingService.ts
class ShippingService {
  // All shipping logic will live here
}
```

**Step 3**: Move functions incrementally
```bash
# For each scattered function:
1. Move Function to ShippingService
2. Update callers to use ShippingService
3. Test
4. Commit
```

**Step 4**: Move related data
```bash
# For each scattered field/config:
1. Move Field to ShippingService (or its config)
2. Update references
3. Test
4. Commit
```

**After consolidation**:
```
Adding "rush shipping" now requires:
- src/services/ShippingService.ts (ONE file)
```

---

### Pattern 2: Config Scatter

**Scout says**: "Config Scatter" - configuration spread across files

**What it looks like**:
```
Changing "tax rate" requires updates in:
- src/config/billing.ts
- src/services/invoice.ts
- src/utils/taxCalculator.ts
- src/api/pricing.ts
```

**Strategy**: Centralize configuration

**Step 1**: Create central config
```typescript
// src/config/tax.ts
export const TAX_CONFIG = {
  defaultRate: 0.1,
  rates: {
    CA: 0.0725,
    NY: 0.08,
  }
};
```

**Step 2**: Replace scattered constants
```typescript
// BEFORE (scattered)
const TAX_RATE = 0.1;  // in billing.ts
const taxRate = 0.1;   // in invoice.ts

// AFTER (centralized)
import { TAX_CONFIG } from '../config/tax';
const rate = TAX_CONFIG.defaultRate;
```

**Step 3**: Test and commit after each file

---

### Pattern 3: Type Scatter

**Scout says**: "Type Scatter" - adding new type requires updates everywhere

**What it looks like**:
```
Adding new PaymentType requires:
- src/types/payment.ts (add type)
- src/services/billing.ts (add switch case)
- src/services/checkout.ts (add switch case)
- src/api/payments.ts (add handler)
- src/ui/PaymentForm.tsx (add UI option)
```

**Root cause**: Switch statements scattered across codebase.

**Strategy**: Replace Conditional with Polymorphism

**Step 1**: Extract interface
```typescript
interface PaymentProcessor {
  process(payment: Payment): Result;
  validate(payment: Payment): boolean;
  calculateFee(amount: number): number;
}
```

**Step 2**: Create implementations
```typescript
class CreditCardProcessor implements PaymentProcessor { ... }
class PayPalProcessor implements PaymentProcessor { ... }
class BankTransferProcessor implements PaymentProcessor { ... }
```

**Step 3**: Replace switches with polymorphism
```typescript
// BEFORE
switch (payment.type) {
  case 'credit_card': return processCreditCard(payment);
  case 'paypal': return processPayPal(payment);
}

// AFTER
const processor = PaymentProcessorFactory.create(payment.type);
return processor.process(payment);
```

**After consolidation**:
```
Adding new PaymentType requires:
- src/processors/NewTypeProcessor.ts (ONE file)
- src/processors/index.ts (register in factory)
```

---

### Pattern 4: Validation Scatter

**Scout says**: "Validation Scatter" - validation rules duplicated across layers

**What it looks like**:
```
Changing "order validation" requires:
- src/api/orders.ts (API validation)
- src/services/orderService.ts (service validation)
- src/ui/OrderForm.tsx (frontend validation)
```

**Strategy**: Combine Functions into Class

**Step 1**: Create central validator
```typescript
// src/validators/OrderValidator.ts
class OrderValidator {
  validate(order: Order): ValidationResult {
    return {
      isValid: this.checkAll(order),
      errors: this.collectErrors(order)
    };
  }

  private checkAll(order: Order): boolean { ... }
  private collectErrors(order: Order): string[] { ... }
}
```

**Step 2**: Replace scattered validation
```typescript
// API layer
const validator = new OrderValidator();
if (!validator.validate(order).isValid) { ... }

// Service layer
const result = this.validator.validate(order);

// UI layer (if same rules apply)
const errors = orderValidator.validate(formData).errors;
```

---

## The Inlining Tactic (Severe Cases)

When scatter is severe and relationships are unclear:

**Strategy**: Inline first, then extract properly

**Step 1**: Create a temporary "gathering" module
```typescript
// TEMP: src/services/OrderEverything.ts
// This will be ugly but intentional
```

**Step 2**: Inline scattered functions into it
```bash
# Use Inline Function aggressively
1. Copy function body into OrderEverything
2. Delete original function
3. Update callers
4. Repeat for all scattered pieces
```

**Step 3**: You now have a Large Class (intentionally)

**Step 4**: Apply Extract Function to organize
```bash
# Now extract clean, cohesive groups:
1. Extract OrderValidation (all validation)
2. Extract OrderPricing (all pricing)
3. Extract OrderPersistence (all DB)
```

**Result**: Scattered code → Temporary mess → Clean modules

---

## Execution Checklist

For each Shotgun Surgery fix:

1. **Identify the concept** being scattered (shipping? payments? validation?)
2. **Create target module** to consolidate into
3. **Move incrementally**:
   - [ ] Move one function
   - [ ] Update callers
   - [ ] Test
   - [ ] Commit
   - [ ] Repeat
4. **Move data** after functions are consolidated
5. **Verify**: Next change should touch ONE module

---

## Safety Protocol

Shotgun Surgery fixes involve widespread changes. Extra caution needed:

1. **Test coverage first**: Ensure tests exist for scattered behavior
2. **Small steps**: Move ONE function at a time
3. **Commit after each move**: Easy rollback if something breaks
4. **Keep both paths temporarily**: Old + new can coexist during migration
5. **Delete old code only after** new path is proven

---

## Success Criteria

After fixing Shotgun Surgery:
- [ ] The "scattered" concept lives in ONE module
- [ ] Adding new behavior requires editing ONE place
- [ ] Related data lives with related behavior
- [ ] All tests pass
- [ ] Git log shows consolidation commits

---

## Anti-Patterns

### ❌ Don't: Create a God Object

```typescript
// BAD: Dumping everything into one class
class ApplicationService {
  processPayment() { ... }
  calculateShipping() { ... }
  validateOrder() { ... }
  sendEmail() { ... }
  generateReport() { ... }
}
```

This creates Divergent Change (opposite problem).

### ✅ Do: Create Focused Modules

```typescript
// GOOD: Cohesive, focused services
class PaymentService { /* only payment */ }
class ShippingService { /* only shipping */ }
class OrderService { /* orchestrates, delegates */ }
```

---

## When to Stop

Don't consolidate if:
- Files change together but serve genuinely different concerns
- Consolidation would create artificial coupling
- The "scatter" is actually proper separation of concerns

**Remember**: The goal is cohesion, not just fewer files.

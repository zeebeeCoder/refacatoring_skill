# Attacking Divergent Change

Use this guide when the **coupling-scout** has identified Divergent Change: one module that changes for many unrelated reasons.

## The Divergent Change Problem

A single module keeps changing because:
- Database schema changes → edit this file
- Payment logic changes → edit this file
- Shipping rules change → edit this file
- UI requirements change → edit this file

**Result**: Mixed concerns, tangled code, hard to understand and modify.

**Goal**: Separate concerns into distinct, focused modules.

## The Separation Strategy

### Phase 1: Understand the Scout Report

The coupling-scout provides:
- **File**: The problematic module
- **Change count**: How often it changes
- **Distinct reasons**: The different contexts triggering changes
- **Pattern type**: Mixed Layers, Mixed Domains, God Object, Kitchen Sink

**High change count + many reasons = attack first.**

### Phase 2: Choose Your Separation Approach

| Pattern from Scout | Separation Approach |
|-------------------|---------------------|
| `Mixed Layers` | Split Phase (data prep → processing) |
| `Mixed Domains` | Extract Class (one per domain) |
| `God Object` | Extract Class (identify responsibilities) |
| `Kitchen Sink` | Move Function (to proper homes) |

---

## Attack Patterns

### Pattern 1: Mixed Layers

**Scout says**: "Mixed Layers" - DB, business logic, UI concerns in same file

**What it looks like**:
```typescript
// OrderService.ts - DOES EVERYTHING
class OrderService {
  // Database layer
  async saveOrder(order: Order) {
    await db.query("INSERT INTO orders...");
  }

  // Business logic layer
  calculateTotal(order: Order) {
    return order.items.reduce((sum, item) => sum + item.price, 0);
  }

  // Presentation layer
  formatOrderForDisplay(order: Order) {
    return "Order #" + order.id + ": $" + this.calculateTotal(order);
  }
}
```

**Strategy**: Split Phase

**Step 1**: Identify the phases
- Phase 1: Data access (DB operations)
- Phase 2: Business logic (calculations)
- Phase 3: Presentation (formatting)

**Step 2**: Extract each phase
```typescript
// OrderRepository.ts (data layer)
class OrderRepository {
  async save(order: Order) { ... }
  async findById(id: string) { ... }
}

// OrderCalculator.ts (business logic)
class OrderCalculator {
  calculateTotal(order: Order) { ... }
  applyDiscount(order: Order, discount: number) { ... }
}

// OrderPresenter.ts (presentation)
class OrderPresenter {
  formatForDisplay(order: Order) { ... }
  formatForEmail(order: Order) { ... }
}
```

**Step 3**: Wire them together
```typescript
// OrderService.ts (now just orchestrates)
class OrderService {
  constructor(
    private repo: OrderRepository,
    private calc: OrderCalculator,
    private presenter: OrderPresenter
  ) {}

  async processOrder(order: Order) {
    const total = this.calc.calculateTotal(order);
    await this.repo.save({ ...order, total });
    return this.presenter.formatForDisplay(order);
  }
}
```

**After separation**:
- DB changes → `OrderRepository.ts`
- Business logic → `OrderCalculator.ts`
- Display changes → `OrderPresenter.ts`

---

### Pattern 2: Mixed Domains

**Scout says**: "Mixed Domains" - different business contexts in same module

**What it looks like**:
```typescript
// OrderService.ts
class OrderService {
  // Ordering domain
  createOrder(items: Item[]) { ... }
  updateOrder(id: string, changes: Partial<Order>) { ... }

  // Payment domain
  processPayment(orderId: string, payment: Payment) { ... }
  refundPayment(orderId: string) { ... }

  // Shipping domain
  calculateShipping(order: Order) { ... }
  updateShippingAddress(orderId: string, address: Address) { ... }

  // Inventory domain
  checkInventory(items: Item[]) { ... }
  reserveInventory(orderId: string) { ... }
}
```

**Strategy**: Extract Class (one per domain)

**Step 1**: Identify the domains
- Orders (CRUD operations)
- Payments (charging, refunds)
- Shipping (calculation, addresses)
- Inventory (stock checks, reservations)

**Step 2**: Extract each domain
```typescript
// OrderManager.ts
class OrderManager {
  createOrder(items: Item[]) { ... }
  updateOrder(id: string, changes: Partial<Order>) { ... }
}

// PaymentService.ts
class PaymentService {
  processPayment(orderId: string, payment: Payment) { ... }
  refundPayment(orderId: string) { ... }
}

// ShippingService.ts
class ShippingService {
  calculateShipping(order: Order) { ... }
  updateAddress(orderId: string, address: Address) { ... }
}

// InventoryService.ts
class InventoryService {
  checkInventory(items: Item[]) { ... }
  reserveInventory(orderId: string) { ... }
}
```

**Step 3**: Create orchestrator if needed
```typescript
// CheckoutService.ts (coordinates domains)
class CheckoutService {
  constructor(
    private orders: OrderManager,
    private payments: PaymentService,
    private shipping: ShippingService,
    private inventory: InventoryService
  ) {}

  async checkout(cart: Cart, payment: Payment) {
    await this.inventory.checkInventory(cart.items);
    const order = await this.orders.createOrder(cart.items);
    const shippingCost = this.shipping.calculateShipping(order);
    await this.payments.processPayment(order.id, payment);
    await this.inventory.reserveInventory(order.id);
    return order;
  }
}
```

---

### Pattern 3: God Object

**Scout says**: "God Object" - one class doing everything

**What it looks like**:
```typescript
// Application.ts - THE GOD
class Application {
  // 500+ lines
  // 30+ methods
  // handles auth, orders, users, payments, reports, emails...
}
```

**Strategy**: Identify responsibilities, extract incrementally

**Step 1**: List all methods, group by responsibility
```
Authentication:
- login(), logout(), validateSession()

Orders:
- createOrder(), updateOrder(), cancelOrder()

Users:
- createUser(), updateUser(), deleteUser()

Reporting:
- generateSalesReport(), generateInventoryReport()
```

**Step 2**: Extract one group at a time
```bash
# Start with the most cohesive group
1. Extract AuthService (login, logout, validateSession)
2. Test
3. Commit
4. Extract UserService (createUser, updateUser, deleteUser)
5. Test
6. Commit
# Continue until God Object is decomposed
```

**Step 3**: God Object becomes thin orchestrator
```typescript
// Application.ts (now just wires things together)
class Application {
  constructor(
    private auth: AuthService,
    private users: UserService,
    private orders: OrderService,
    private reports: ReportService
  ) {}
  // Minimal orchestration logic only
}
```

---

### Pattern 4: Kitchen Sink

**Scout says**: "Kitchen Sink" - utility file that keeps growing

**What it looks like**:
```typescript
// utils.ts - THE JUNK DRAWER
export function formatDate(date: Date) { ... }
export function formatCurrency(amount: number) { ... }
export function validateEmail(email: string) { ... }
export function validatePhone(phone: string) { ... }
export function calculateTax(amount: number) { ... }
export function parseCSV(data: string) { ... }
export function generateUUID() { ... }
// ... 50 more unrelated functions
```

**Strategy**: Move Function to proper homes

**Step 1**: Categorize functions
```
Formatting:
- formatDate, formatCurrency

Validation:
- validateEmail, validatePhone

Calculations:
- calculateTax

Parsing:
- parseCSV

General:
- generateUUID
```

**Step 2**: Create focused utility modules
```typescript
// utils/formatting.ts
export function formatDate(date: Date) { ... }
export function formatCurrency(amount: number) { ... }

// utils/validation.ts
export function validateEmail(email: string) { ... }
export function validatePhone(phone: string) { ... }

// utils/tax.ts (or move to domain service)
export function calculateTax(amount: number) { ... }
```

**Step 3**: Update imports incrementally
```bash
# For each caller of utils.ts:
1. Update import to specific utility module
2. Test
3. Commit
4. Repeat until utils.ts is empty
5. Delete utils.ts
```

---

## Execution Protocol

For each Divergent Change fix:

### Step 1: Map the Concerns
```bash
# List all functions in the file
# Group by "reason to change"
# Each group = one potential module
```

### Step 2: Extract Incrementally
```bash
# For each concern group:
1. Create new module
2. Move ONE function
3. Update callers
4. Test
5. Commit
6. Repeat until group is extracted
```

### Step 3: Verify Separation
```bash
# Check that changes are now localized:
git log --oneline src/services/PaymentService.ts
# Should show only payment-related commits
```

---

## Safety Protocol

Divergent Change fixes involve splitting modules:

1. **Keep original file during migration**: Delete only when fully extracted
2. **One concern at a time**: Don't extract everything at once
3. **Test after each extraction**: Verify behavior unchanged
4. **Commit after each move**: Easy rollback
5. **Update imports incrementally**: Don't break callers

---

## Success Criteria

After fixing Divergent Change:
- [ ] Each new module has ONE reason to change
- [ ] Original file is deleted (or minimal orchestration only)
- [ ] Git history shows focused changes per module
- [ ] All tests pass
- [ ] No circular dependencies created

---

## Anti-Patterns

### ❌ Don't: Create Shotgun Surgery

```typescript
// BAD: Now every feature needs multiple files
class OrderValidator { validate() }
class OrderSaver { save() }
class OrderNotifier { notify() }
class OrderLogger { log() }
// Adding a feature now touches 4+ files
```

This creates Shotgun Surgery (opposite problem).

### ✅ Do: Keep Related Things Together

```typescript
// GOOD: Cohesive by domain, not by technical layer
class OrderService {
  validate() { ... }  // Validation for orders
  save() { ... }      // Persistence for orders
  notify() { ... }    // Notifications for orders
  // All ORDER-related behavior in ONE place
}

class PaymentService {
  validate() { ... }  // Validation for payments
  process() { ... }   // Processing for payments
  // All PAYMENT-related behavior in ONE place
}
```

---

## When to Stop

Don't separate if:
- The "different reasons" are actually related
- Separation would scatter cohesive logic
- The module is small and understandable as-is

**Remember**: The goal is cohesion by concern, not just smaller files.

---

## Shotgun Surgery vs Divergent Change

These are opposites. Be careful not to create one while fixing the other:

| Problem | Symptom | Fix | Risk |
|---------|---------|-----|------|
| **Shotgun Surgery** | 1 change → N files | Consolidate | May create Divergent Change |
| **Divergent Change** | N reasons → 1 file | Separate | May create Shotgun Surgery |

**Balance**: Group by **cohesive concern**, not by technical layer or arbitrary file count.

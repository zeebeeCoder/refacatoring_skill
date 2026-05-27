# Attacking Long Functions

Use this guide when the **long-function-scout** has identified a function that needs decomposition.

## The Long Function Problem

Long functions are hard to understand because:
- **Semantic distance**: Too much "how" obscures the "what"
- **Cognitive overload**: Too many details to hold in working memory
- **Change difficulty**: Hard to modify without breaking something

**Goal**: Decompose into short, well-named functions (ideally <6 lines each).

## The Decomposition Strategy

### Phase 1: Understand the Scout Report

The long-function-scout provides:
- **Priority score**: (LineCount × Complexity × Churn) / 100
- **Patterns**: Tags like "Variable Clutter", "Nested Conditionals", etc.
- **Metrics**: Line count, complexity score, churn frequency

**High churn + high complexity = attack first.**

---

### Phase 2: Choose Your Attack Based on Patterns

The scout identifies internal patterns. Each pattern requires a specific approach.

| Pattern from Scout | Preparatory Refactoring | Then Extract |
|-------------------|------------------------|--------------|
| `Comment Dense` | None needed | Extract where comments are |
| `Variable Clutter` | Replace Temp with Query | Extract calculations |
| `Nested Conditionals` | Decompose Conditional | Extract condition + branches |
| `Switch Abuse` | None | Extract each case leg |
| `Loop Complexity` | Split Loop | Extract each loop |
| `Scattered Logic` | Slide Statements | Extract grouped logic |
| `Parameter Bloat` | Introduce Parameter Object | Extract with object param |
| `Deep Entanglement` | Replace Function with Command | Extract command methods |

---

## Attack Patterns

### Pattern 1: Comment Dense (Low Hanging Fruit)

**Scout says**: "Comment Dense"

**What it looks like**:
```javascript
function processOrder(order) {
  // Validate order data
  if (!order.items || order.items.length === 0) {
    throw new Error("Empty order");
  }

  // Calculate totals
  const subtotal = order.items.reduce((sum, item) => sum + item.price, 0);
  const tax = subtotal * 0.1;

  // Save to database
  db.orders.insert({ orderId: order.id, total: subtotal + tax });

  return subtotal + tax;
}
```

**Strategy**: Comments mark extraction boundaries
1. Each comment → new function
2. Name function after the comment's intent
3. Extract directly (no preparation needed)

**After extraction**:
```javascript
function processOrder(order) {
  validateOrder(order);
  const total = calculateTotal(order.items);
  saveOrder(order.id, total);
  return total;
}

function validateOrder(order) {
  if (!order.items || order.items.length === 0) {
    throw new Error("Empty order");
  }
}

function calculateTotal(items) {
  const subtotal = items.reduce((sum, item) => sum + item.price, 0);
  const tax = subtotal * 0.1;
  return subtotal + tax;
}

function saveOrder(orderId, total) {
  db.orders.insert({ orderId, total });
}
```

**Result**: 25-line function → 4-line orchestrator + 3 small functions.

---

### Pattern 2: Variable Clutter

**Scout says**: "Variable Clutter"

**What it looks like**:
```javascript
function calculatePrice(order) {
  const basePrice = order.quantity * order.itemPrice;
  const quantityDiscount = Math.max(0, order.quantity - 500) * order.itemPrice * 0.05;
  const discountedBase = basePrice - quantityDiscount;
  const shipping = Math.min(discountedBase * 0.1, 100);
  const total = discountedBase + shipping;
  return total;
}
```

**Problem**: 5 temporary variables create parameter burden for extraction.

**Strategy**: **Replace Temp with Query**
1. Turn each temp into a query function
2. This eliminates the temp and makes extraction easier
3. Extract the main flow

**Step 1: Replace temps with queries**:
```javascript
function basePrice(order) {
  return order.quantity * order.itemPrice;
}

function quantityDiscount(order) {
  return Math.max(0, order.quantity - 500) * order.itemPrice * 0.05;
}

function discountedBase(order) {
  return basePrice(order) - quantityDiscount(order);
}

function shipping(order) {
  return Math.min(discountedBase(order) * 0.1, 100);
}

function calculatePrice(order) {
  return discountedBase(order) + shipping(order);
}
```

**Result**: Complex calculation → pipeline of named queries.

---

### Pattern 3: Nested Conditionals

**Scout says**: "Nested Conditionals"

**What it looks like**:
```javascript
function getDiscount(customer, order) {
  let discount = 0;
  if (customer.isPremium) {
    if (order.total > 1000) {
      if (customer.yearsActive > 5) {
        discount = order.total * 0.15;
      } else {
        discount = order.total * 0.10;
      }
    } else {
      discount = order.total * 0.05;
    }
  } else {
    if (order.total > 500) {
      discount = order.total * 0.03;
    }
  }
  return discount;
}
```

**Problem**: 4 levels of nesting obscure the logic.

**Strategy**: **Decompose Conditional**
1. Extract the condition into a query
2. Extract each branch into a function
3. Main function becomes flat

**After decomposition**:
```javascript
function getDiscount(customer, order) {
  if (isPremiumWithLargeOrder(customer, order)) {
    return getPremiumLargeOrderDiscount(customer, order);
  }
  if (isPremiumCustomer(customer)) {
    return getPremiumSmallOrderDiscount(order);
  }
  if (isLargeOrder(order)) {
    return getStandardLargeOrderDiscount(order);
  }
  return 0;
}

function isPremiumWithLargeOrder(customer, order) {
  return customer.isPremium && order.total > 1000;
}

function getPremiumLargeOrderDiscount(customer, order) {
  return customer.yearsActive > 5 ? order.total * 0.15 : order.total * 0.10;
}

function isPremiumCustomer(customer) {
  return customer.isPremium;
}

function getPremiumSmallOrderDiscount(order) {
  return order.total * 0.05;
}

function isLargeOrder(order) {
  return order.total > 500;
}

function getStandardLargeOrderDiscount(order) {
  return order.total * 0.03;
}
```

**Result**: Nested mess → flat, readable guard clauses.

---

### Pattern 4: Switch Abuse

**Scout says**: "Switch Abuse"

**What it looks like**:
```javascript
function processPayment(payment) {
  switch (payment.type) {
    case 'credit_card':
      const ccProcessor = new CreditCardProcessor();
      const ccFee = payment.amount * 0.029;
      return ccProcessor.charge(payment.cardNumber, payment.amount + ccFee);
    case 'paypal':
      const ppProcessor = new PayPalProcessor();
      const ppFee = payment.amount * 0.035;
      return ppProcessor.process(payment.email, payment.amount + ppFee);
    case 'bank_transfer':
      const btProcessor = new BankTransferProcessor();
      return btProcessor.transfer(payment.accountNumber, payment.amount);
    default:
      throw new Error("Unknown payment type");
  }
}
```

**Problem**: Each case has substantial logic.

**Strategy**: Extract each case leg
1. Extract each case into its own function
2. Switch becomes a simple dispatcher

**After extraction**:
```javascript
function processPayment(payment) {
  switch (payment.type) {
    case 'credit_card':
      return processCreditCard(payment);
    case 'paypal':
      return processPayPal(payment);
    case 'bank_transfer':
      return processBankTransfer(payment);
    default:
      throw new Error("Unknown payment type");
  }
}

function processCreditCard(payment) {
  const processor = new CreditCardProcessor();
  const fee = payment.amount * 0.029;
  return processor.charge(payment.cardNumber, payment.amount + fee);
}

function processPayPal(payment) {
  const processor = new PayPalProcessor();
  const fee = payment.amount * 0.035;
  return processor.process(payment.email, payment.amount + fee);
}

function processBankTransfer(payment) {
  const processor = new BankTransferProcessor();
  return processor.transfer(payment.accountNumber, payment.amount);
}
```

**Result**: 20-line switch → 4-line dispatcher + 3 focused functions.

---

### Pattern 5: Loop Complexity

**Scout says**: "Loop Complexity"

**What it looks like**:
```javascript
function analyzeOrders(orders) {
  let totalRevenue = 0;
  let totalItems = 0;
  const customerStats = {};

  for (const order of orders) {
    // Revenue tracking
    totalRevenue += order.total;

    // Item counting
    for (const item of order.items) {
      totalItems += item.quantity;
    }

    // Customer aggregation
    if (!customerStats[order.customerId]) {
      customerStats[order.customerId] = { count: 0, revenue: 0 };
    }
    customerStats[order.customerId].count++;
    customerStats[order.customerId].revenue += order.total;
  }

  return { totalRevenue, totalItems, customerStats };
}
```

**Problem**: Loop does 3 different things (revenue, items, customers).

**Strategy**: **Split Loop**
1. Separate each concern into its own loop
2. Extract each loop into a function
3. Use pipelines if possible

**After splitting**:
```javascript
function analyzeOrders(orders) {
  return {
    totalRevenue: calculateTotalRevenue(orders),
    totalItems: countTotalItems(orders),
    customerStats: aggregateCustomerStats(orders)
  };
}

function calculateTotalRevenue(orders) {
  return orders.reduce((sum, order) => sum + order.total, 0);
}

function countTotalItems(orders) {
  return orders.reduce((sum, order) => {
    return sum + order.items.reduce((itemSum, item) => itemSum + item.quantity, 0);
  }, 0);
}

function aggregateCustomerStats(orders) {
  return orders.reduce((stats, order) => {
    if (!stats[order.customerId]) {
      stats[order.customerId] = { count: 0, revenue: 0 };
    }
    stats[order.customerId].count++;
    stats[order.customerId].revenue += order.total;
    return stats;
  }, {});
}
```

**Result**: Multi-purpose loop → 3 single-purpose pipelines.

---

### Pattern 6: Scattered Logic

**Scout says**: "Scattered Logic"

**What it looks like**:
```javascript
function processOrder(order) {
  const total = calculateTotal(order);
  logEvent("order_started", order.id);      // Logging
  const tax = total * TAX_RATE;             // Calculation
  validateCustomer(order.customerId);        // Validation
  const shipping = calculateShipping(order); // Calculation
  logEvent("order_calculated", order.id);    // Logging
  const final = total + tax + shipping;      // Calculation
  return final;
}
```

**Problem**: Calculation logic is interspersed with logging and validation.

**Strategy**: **Slide Statements**
1. Group related statements together
2. Move unrelated statements to the edges
3. Extract the grouped logic

**After sliding**:
```javascript
function processOrder(order) {
  validateCustomer(order.customerId);
  logEvent("order_started", order.id);

  const final = calculateFinalPrice(order);

  logEvent("order_calculated", order.id);
  return final;
}

function calculateFinalPrice(order) {
  const total = calculateTotal(order);
  const tax = total * TAX_RATE;
  const shipping = calculateShipping(order);
  return total + tax + shipping;
}
```

**Result**: Scattered logic → clean separation of concerns.

---

### Pattern 7: Parameter Bloat

**Scout says**: "Parameter Bloat"

**What it looks like**:
```javascript
function createInvoice(customerId, customerName, customerEmail,
                       orderId, orderDate, orderTotal,
                       shippingAddress, billingAddress) {
  // ... 20 lines using all these parameters
}
```

**Problem**: 8 parameters suggest a hidden data structure.

**Strategy**: **Introduce Parameter Object**
1. Group related parameters into objects
2. Pass objects instead of primitives
3. Extract functions become cleaner

**After introducing objects**:
```javascript
function createInvoice(customer, order, addresses) {
  validateInvoiceData(customer, order);
  const invoice = buildInvoice(customer, order);
  return finalizeInvoice(invoice, addresses);
}

// Each function now has ≤3 parameters
```

**Result**: 8 parameters → 3 cohesive objects.

---

### Pattern 8: Deep Entanglement (The Beast)

**Scout says**: "Deep Entanglement" (rare, score 5)

**What it looks like**: 100+ line function where every variable is used throughout, with complex interdependencies.

**Problem**: No clean boundaries for extraction exist.

**Strategy**: **Replace Function with Command** (advanced)
1. Encapsulate the entire function into a command object
2. Turn local variables into fields
3. Extract methods from the command object
4. Eventually inline the command if it becomes simple enough

This is a last resort for the most complex cases. In practice, most functions can be decomposed using patterns 1-7.

---

## Execution Order

When scout reports multiple patterns, attack in this order:

1. **Scattered Logic** (Slide Statements) → groups code for extraction
2. **Variable Clutter** (Replace Temp with Query) → reduces parameter burden
3. **Nested Conditionals / Switch Abuse** → flattens structure
4. **Loop Complexity** → simplifies iteration logic
5. **Comment Dense** → extract now-clean boundaries

**Why this order?**: Each step makes the next one easier.

---

## Success Criteria

After decomposition:
- [ ] Main function is <6 lines (orchestration only)
- [ ] Each extracted function has a clear, single purpose
- [ ] Function names reveal intent
- [ ] All tests pass
- [ ] Future changes are easier (each function is independently modifiable)

---

## When to Stop

Don't decompose if:
- Function is already <6 lines and clear
- Extraction creates more confusion than clarity
- The function is test/setup code (boilerplate is OK)
- You're just moving complexity, not reducing it

**Remember**: The goal is understanding, not achieving a specific line count.

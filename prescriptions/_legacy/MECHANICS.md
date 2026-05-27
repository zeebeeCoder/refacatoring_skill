# Extract Function: The Core Mechanics

This is the standard 5-step algorithm for Extract Function refactoring. Use this when the code is ready for extraction (no blockers present).

## The 5-Step Algorithm

### Step 1: Scope Scan

Identify the code to extract and analyze its dependencies.

**Actions**:
1. Identify exact lines to extract
2. Find variables **used** in the fragment that are **declared outside** its scope
3. **Critical Check**: Are any of these variables **modified** (reassigned) inside the fragment?

**Decision Tree**:
- **NO variables modified** → Parameters (proceed to Step 2)
- **ONE variable modified** → Must return this value
- **MULTIPLE variables modified** → STOP. Apply **Split Variable** first.

**Example**:
```javascript
// Fragment to extract:
const shippingCost = weight * 0.5;  // weight: used, not declared here
const tax = shippingCost * 0.1;     // shippingCost: local
totalPrice += shippingCost + tax;   // totalPrice: MODIFIED

// Analysis:
// - weight: parameter
// - totalPrice: modified → must RETURN
// - shippingCost, tax: local → move into function
```

---

### Step 2: Create Target Function

Create new function and copy the code.

**Actions**:
1. Create function with **intention-revealing name**
   - Look for comments near the code
   - Name describes **what**, not **how**
   - Use domain language

   Good: `calculateShippingCost(weight, region)`
   Bad: `processWeight(w, r)`

2. Copy extracted code into function body (don't modify yet)

**Example**:
```javascript
function calculateShippingCost(weight) {
  const shippingCost = weight * 0.5;
  const tax = shippingCost * 0.1;
  return shippingCost + tax;
}
```

---

### Step 3: Parameterize

Pass variables identified in Step 1 as arguments.

**Actions**:
1. Add parameter for each variable **used but not declared** in fragment
2. Keep original variable names for clarity
3. Variables **only used inside** fragment stay as local declarations

**Example**:
```javascript
// weight: parameter (used but not declared in fragment)
// shippingCost, tax: local (declared in fragment)

function calculateShippingCost(weight) {
  const shippingCost = weight * 0.5;
  const tax = shippingCost * 0.1;
  return shippingCost + tax;
}
```

---

### Step 4: Replace & Call

Replace original code with function call.

**Actions**:
1. Remove original code fragment
2. Replace with function call
3. If variable was modified, assign return value:
   ```javascript
   totalPrice += calculateShippingCost(weight);
   ```
4. If no variables modified, just call:
   ```javascript
   displayWelcome();
   ```

**Example**:
```javascript
// BEFORE:
function processOrder(order) {
  let totalPrice = order.basePrice;
  const weight = order.weight;

  const shippingCost = weight * 0.5;
  const tax = shippingCost * 0.1;
  totalPrice += shippingCost + tax;

  return totalPrice;
}

// AFTER:
function processOrder(order) {
  let totalPrice = order.basePrice;
  const weight = order.weight;

  totalPrice += calculateShippingCost(weight);

  return totalPrice;
}

function calculateShippingCost(weight) {
  const shippingCost = weight * 0.5;
  const tax = shippingCost * 0.1;
  return shippingCost + tax;
}
```

---

### Step 5: Find Other Duplicates

Search codebase for similar code and replace with function calls.

**Actions**:
1. Use Grep to search for similar patterns
2. For each occurrence:
   - Verify it's the same logic
   - Replace with function call
   - Adjust parameter names as needed
   - **Compile and test after each replacement**

**Example**:
```bash
# Search for similar patterns
grep -r "weight \* 0.5" src/
```

Replace each occurrence, test, commit.

---

## Testing Protocol

After **each step**:
1. Compile the code
2. Run tests
3. If tests fail → revert and use smaller steps
4. If tests pass → commit to local repo

**Commit messages**:
```
Step 1: Analyze scope for extracting calculateShippingCost
Step 2: Create calculateShippingCost function
Step 3: Parameterize with weight
Step 4: Replace original code with function call
Step 5: Replace 2 other occurrences
```

---

## Common Scenarios

### Scenario A: No Variables Used
```javascript
// Code to extract:
console.log("=================");

// Extraction:
function printBorder() {
  console.log("=================");
}

// Usage:
printBorder();
```

### Scenario B: Read-Only Parameters
```javascript
// Code to extract (uses 'items' but doesn't modify it):
const total = items.reduce((sum, item) => sum + item.price, 0);

// Extraction:
function calculateTotal(items) {
  return items.reduce((sum, item) => sum + item.price, 0);
}

// Usage:
const total = calculateTotal(items);
```

### Scenario C: Modified Variable (Return Value)
```javascript
// Code to extract (modifies 'result'):
result += data[i] * 2;
result = Math.max(result, 100);

// Extraction:
function processValue(current, value) {
  let result = current;
  result += value * 2;
  result = Math.max(result, 100);
  return result;
}

// Usage:
result = processValue(result, data[i]);
```

---

## Naming Guidelines

Function names should reveal **intent**, not implementation:

| Bad (How) | Good (What) |
|-----------|-------------|
| `loopThroughItems()` | `calculateTotal()` |
| `checkIfGreaterThan()` | `isEligibleForDiscount()` |
| `addTaxAndShipping()` | `calculateFinalPrice()` |
| `doValidation()` | `validateOrderData()` |

**Sources for good names**:
1. Comments near the code
2. Business domain language
3. What question does this code answer?

---

## When Extraction Fails

If extraction feels awkward or creates bloated parameters:

**Problem**: 4+ parameters needed
**Solution**: Read [ATTACKING_LONG_FUNCTIONS.md](ATTACKING_LONG_FUNCTIONS.md) for **Replace Temp with Query**

**Problem**: Variables are interspersed with unrelated code
**Solution**: Apply **Slide Statements** first to group related code

**Problem**: Multiple variables are modified
**Solution**: Apply **Split Variable** to separate concerns

These preparatory refactorings are covered in the attack files.

# Refactoring Skill for Coding Agents

This repository contains a refactoring and code-quality skill intended for **coding agents**, but designed to be **driven by humans**.

The goal is not to let an agent rewrite code blindly. The goal is to give a human operator a structured way to ask an agent to inspect, measure, explain, and improve existing software in small, behavior-preserving steps.

The skill is inspired by classic refactoring practice: improve the internal structure of software so it is easier to understand and cheaper to modify, without changing its observable behavior.

## How to Use This Skill

Use this skill when you want an agent to help with questions like:

- “What should I clean up first?”
- “Where is the riskiest code?”
- “Why is this module hard to change?”
- “Help me decompose this long function.”
- “Find duplicated logic and suggest a safe refactoring path.”
- “Measure complexity before we touch this code.”

The human stays in control:

1. Ask the agent to run diagnostics.
2. Review the evidence.
3. Pick a target.
4. Ask for a small, mechanical refactoring.
5. Run tests.
6. Repeat.

## Core Skills

These are the mechanical transformations an agent may propose or apply. Each one should be done in very small steps, with tests or other verification after each step.

- **Function extraction and inlining**  
  Move understanding out of the developer’s head and into named code with `Extract Function`; remove unnecessary indirection with `Inline Function`.

- **Variable management**  
  Clarify complex expressions with `Extract Variable`; remove noisy names with `Inline Variable`; replace temporary state with `Replace Temp with Query`.

- **Encapsulation**  
  Protect global, shared, or mutable data using `Encapsulate Variable` and `Encapsulate Record`.

- **Phase splitting**  
  Use `Split Phase` to divide complex logic into sequential stages that communicate through an intermediate structure.

- **Simplifying conditionals**  
  Replace nested conditionals with guard clauses to make unusual paths obvious; use polymorphism or dispatch when variant behavior is better represented structurally.

- **Moving features**  
  Reorganize responsibilities with `Move Function`, `Move Field`, and related transformations when behavior belongs somewhere else.

## Diagnostics: Code Smells

Diagnostics help decide **when** and **where** to refactor. The skill includes guidance and scripts for identifying common hotspots.

### Bloaters

Look for:

- Long functions
- Large classes
- Long parameter lists
- Data clumps

### Coupling and Mutability Issues

High-risk smells include:

- Global data
- Mutable shared data
- Feature envy
- Message chains

### Change Preventers

These indicate that the code is expensive to modify:

- Divergent change: one module changes for many unrelated reasons
- Shotgun surgery: one small change requires edits across many files

## Playbooks

### Everyday Refactoring

Refactoring should usually be opportunistic and continuous, not a separate ceremony.

Useful rules:

- **Rule of Three**: do it once; wince the second time; refactor the third time.
- **Preparatory Refactoring**: before adding a feature, reshape the code so the feature is easy to add.
- **Comprehension Refactoring**: when you understand confusing code, encode that understanding directly in the code.
- **Litter-Pickup Refactoring**: clean up small issues as you encounter them, or make a note and return after the current task.
- **Camping Rule**: leave the codebase healthier than you found it.
- **Two Hats Principle**: know whether you are adding behavior or refactoring structure. Do not mix the two accidentally.

### Safely Modifying High-Risk Code

For complex or poorly tested code, especially code with high CRAP scores:

1. **Add tests first**  
   Establish a safety net around the behavior you are about to preserve.

2. **Refactor complexity**  
   Apply mechanical transformations such as `Extract Function`, guard clauses, or phase splitting.

3. **Preserve behavior**  
   Do not rewrite or restructure beyond the stated goal. Run tests after each micro-step and revert immediately if behavior changes unexpectedly.

## Code Quality Metrics

The skill encourages measuring before prescribing.

Useful metrics include:

- **Branch coverage**  
  Prefer branch coverage over line coverage. Line coverage alone can hide untested decision paths.

- **Cyclomatic complexity**  
  Keep methods around `≤ 10` where practical. Complexity determines the minimum number of paths that need testing. A score around `30` is a strong refactoring signal.

- **Cognitive complexity**  
  Use this to estimate human understandability. Deep nesting and hard-to-follow control flow are strong decomposition signals.

- **CRAP score**  
  Combines cyclomatic complexity and test coverage. A score of `≥ 30` indicates high-risk code that usually needs tests and refactoring before further modification.

## Repository Structure

```text
.
├── SKILL.md                 # Main agent skill instructions
├── diagnostics/             # Diagnostic guides for smells and metrics
├── prescriptions/           # Refactoring recipes and playbooks
├── references/              # Supporting reference material
├── scripts/                 # Diagnostic helper scripts
└── setup/                   # Setup notes for coverage and tooling
```

## Operating Principle

This skill is for agent-assisted refactoring, not agent-autonomous rewriting.

A good session should look like this:

```text
measure → explain → choose → change one small thing → verify → repeat
```

The agent should provide evidence and small safe moves. The human should decide direction and review every meaningful change.

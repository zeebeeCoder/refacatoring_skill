# Setting up Coverage for CRAP

If your project has no test coverage configured, CRAP collapses to a CC-only ranking. This guide takes you from zero → real CRAP scores in 10 minutes.

## Contents

- [Why Istanbul and not V8](#why-istanbul-and-not-v8)
- [Vitest setup](#vitest-setup)
- [Jest setup](#jest-setup)
- [Mocha + nyc setup](#mocha--nyc-setup)
- [package.json script conventions](#packagejson-script-conventions)
- [Monorepos (turborepo, pnpm workspaces, nx)](#monorepos)
- [Sanity-check commands](#sanity-check-commands)
- [Common gotchas](#common-gotchas)
- [Minimal setup, one paste](#minimal-setup-one-paste)

## Why Istanbul and not V8

Node ships a built-in V8 coverage collector and most runners default to it because it's faster. But the CRAP joiner (`scripts/crap.mjs`) reads **Istanbul** format — specifically the per-file `statementMap` + `s` (hit counts) fields it produces. V8 coverage emits offset-based data that can't be joined against lizard's per-function line ranges without an extra conversion pass.

**Rule:** whichever runner you use, configure it to emit Istanbul JSON, not V8.

Also: some runners emit multiple reporters. You can keep your human-readable `text` / `html` reports — just add `json` alongside.

## Vitest setup

```bash
npm install -D @vitest/coverage-istanbul
```

**Not** `@vitest/coverage-v8`. The default Vitest coverage provider is V8; you must switch.

### `vitest.config.ts`

```ts
import { defineConfig } from 'vitest/config';

export default defineConfig({
  test: {
    coverage: {
      provider: 'istanbul',
      reporter: ['text', 'json'],           // 'json' → coverage-final.json
      reportsDirectory: './coverage',
      include: ['src/**/*.{ts,tsx}'],
      exclude: [
        '**/*.{test,spec}.ts',
        '**/node_modules/**',
        '**/dist/**',
        '**/build/**',
        '**/*.d.ts',
      ],
      all: true,               // critical — see below
      reportOnFailure: true,   // critical — see below
    },
  },
});
```

### Two flags that are load-bearing

**`all: true`** — without it, Vitest only reports files the tests touched. Untested files silently vanish from the coverage JSON, so CRAP never sees them and they become Quadrant D (healthy) by accident. With `all: true`, untested files get real 0% entries and correctly flag as Quadrant A minefields.

**`reportOnFailure: true`** — by default, Vitest **writes no coverage file when any test fails**. If your repo has pre-existing failing tests (very common in real codebases), `vitest run --coverage` completes, prints no error about coverage, and leaves `coverage/coverage-final.json` nonexistent. CRAP then falls back to "no coverage" mode and you think the setup is broken. With `reportOnFailure: true`, Vitest writes the coverage file even on red tests.

### Run it

```bash
npx vitest run --coverage
ls coverage/coverage-final.json  # should exist
```

## Jest setup

Jest uses Istanbul by default — you just need to add the JSON reporter.

### `jest.config.js` / `jest.config.ts`

```js
module.exports = {
  collectCoverage: true,                // or pass --coverage at CLI
  coverageDirectory: 'coverage',
  coverageReporters: ['text', 'json'],  // 'json' → coverage-final.json
  collectCoverageFrom: [
    'src/**/*.{ts,tsx,js,jsx}',
    '!**/*.{test,spec}.{ts,tsx,js,jsx}',
    '!**/*.d.ts',
  ],
};
```

`collectCoverageFrom` is the Jest equivalent of Vitest's `all: true` + `include`/`exclude`. It tells Jest which files must appear in the coverage report regardless of whether tests touched them.

### Run it

```bash
npx jest --coverage --coverageReporters=json
ls coverage/coverage-final.json
```

## Mocha + nyc setup

Mocha has no built-in coverage. Use `nyc` (the CLI for Istanbul).

```bash
npm install -D nyc
```

### `.nycrc.json`

```json
{
  "reporter": ["text", "json"],
  "report-dir": "./coverage",
  "include": ["src/**/*.{ts,tsx,js,jsx}"],
  "exclude": [
    "**/*.{test,spec}.{ts,tsx,js,jsx}",
    "**/node_modules/**",
    "**/dist/**"
  ],
  "all": true,
  "extension": [".ts", ".tsx", ".js", ".jsx"]
}
```

### Run it

```bash
npx nyc mocha
ls coverage/coverage-final.json
```

For TypeScript: `nyc` needs a source map loader. The simplest path is `tsx` + `ts-node/esm`:

```bash
npm install -D tsx
npx nyc --require tsx mocha
```

## package.json script conventions

Standardize on these names so the CRAP command is always the same:

```json
{
  "scripts": {
    "test": "vitest run",
    "test:coverage": "vitest run --coverage",
    "crap": "bash ~/.claude/skills/refactoring/scripts/run-crap.sh --source src/ --coverage coverage/coverage-final.json --out crap-report.json",
    "crap:fresh": "npm run test:coverage && npm run crap"
  }
}
```

- `npm run crap` — trusts the existing coverage file.
- `npm run crap:fresh` — re-runs tests first. Use this before acting on a report.

## Monorepos

In a turborepo / pnpm workspace / nx setup, each package has its own `coverage-final.json`. Rank **per package** — comparing CRAP across packages with different test strategies is apples-to-oranges.

Per-package invocation:

```bash
cd apps/node-agent
npm run test:coverage
bash ~/.claude/skills/refactoring/scripts/run-crap.sh \
  --source src/ \
  --coverage coverage/coverage-final.json \
  --out ../../.crap/node-agent.json
```

Aggregate view (optional):

```bash
# Run crap in each package, then stitch the JSON files together
mkdir -p .crap
for pkg in apps/*/; do
  (cd "$pkg" && npm run test:coverage && npm run crap -- --out "$(pwd)/../../.crap/$(basename $(pwd)).json")
done
# Combine — each file has its own source_root, keep them separate
ls .crap/
```

## Sanity-check commands

**Do this every time you set up a new project.** A coverage file can be wrong in ways that produce plausible-looking CRAP reports with completely misleading scores. The two failure modes are "file doesn't exist at all" (silent, especially with failing tests — see `reportOnFailure`) and "file exists but measures the wrong thing" (silent, usually a path/include mismatch).

After a coverage run, verify:

1. **File exists.** `ls coverage/coverage-final.json` should not error.
2. **Shape is Istanbul.** Run the node check below — `statementMap` must be non-empty.
3. **Eyeball 4 files by hand.** Pick 2 files you *know* have tests and 2 you *know* don't. Grep their coverage %. If the known-tested ones show 0% or the known-untested ones show 100%, your `include`/`exclude` or build path is misconfigured — **do not trust the CRAP report until this passes**.

### Automated checks

```bash
# Should print a number > 0
node -e 'console.log("files in coverage:", Object.keys(require("./coverage/coverage-final.json")).length)'

# Inspect the first file — must have statementMap with non-empty keys
node -e '
  const c = require("./coverage/coverage-final.json");
  const f = Object.keys(c)[0];
  console.log("file:", f);
  console.log("has statementMap:", !!c[f].statementMap);
  console.log("statement count:", Object.keys(c[f].statementMap || {}).length);
  console.log("has s (hit counts):", !!c[f].s);
'
```

If `statementMap` is empty or missing, you're on the wrong provider (V8, or an old reporter).

## Common gotchas

| Symptom | Cause | Fix |
|---|---|---|
| `scan.coverage.functions_with_measured_coverage_pct` is 0% | V8 provider, or paths differ between lizard and coverage | Switch to `@vitest/coverage-istanbul`; confirm both tools see the same absolute paths |
| Untested files don't appear in CRAP output | Runner only reports files tests touched | Set `all: true` (Vitest/nyc) or `collectCoverageFrom` (Jest) |
| Stale warning every run | You edit source without re-running tests | Use `crap:fresh` |
| Coverage includes test files themselves | Missing `exclude` patterns | Exclude `**/*.{test,spec}.{ts,tsx,js,jsx}` |
| 0% on files that *are* tested | Tests live in a different package than the source | In monorepos, run from the package that owns the tests |
| `CRAP:0` for most functions, `cov=100%` | Coverage file measured a different build (e.g., dist/) not source | Check `include` pattern targets `src/` not the build output |
| Huge `coverage-final.json` (100MB+) | Accidentally including `node_modules` | Add `**/node_modules/**` to `exclude` |
| Coverage runs but `coverage-final.json` missing | Only `html` or `text` reporters configured | Add `'json'` to `reporter` array |
| Coverage runs green, no JSON file, no error | **Failing tests suppressed the coverage write** (Vitest default) | Set `reportOnFailure: true` in `coverage` config |
| "CRAP says everything is 0% covered" but tests pass locally | Coverage file measured a different build (e.g., `dist/`) rather than source | Check `include` targets `src/`, not build output. Eyeball 2–3 files you know are tested — if they show 0%, paths are mismatched |

## Minimal setup, one paste (Vitest project)

```bash
# 1. Install
npm install -D @vitest/coverage-istanbul

# 2. In vitest.config.ts, add under `test`:
#    coverage: {
#      provider: 'istanbul',
#      reporter: ['text', 'json'],
#      all: true,
#      reportOnFailure: true,   // write coverage even if tests fail
#      include: ['src/**/*.{ts,tsx}'],
#      exclude: ['**/*.{test,spec}.ts','**/node_modules/**','**/dist/**','**/*.d.ts'],
#    }

# 3. In package.json, add under `scripts`:
#    "test:coverage": "vitest run --coverage",
#    "crap:fresh": "vitest run --coverage && bash ~/.claude/skills/refactoring/scripts/run-crap.sh --source src/ --coverage coverage/coverage-final.json --out crap-report.json"

# 4. Run
npm run crap:fresh

# 5. Inspect
cat crap-report.json | jq '.scan.coverage, .candidates[0:5]'
```

If you see `"mode": "measured"` and a real `functions_with_measured_coverage_pct`, you're fully operational.

### One-shot preflight

Before running CRAP for real in a fresh project, run the preflight — it catches `reportOnFailure`, wrong-provider, stale-coverage, and path-mismatch failures in one pass:

```bash
bash ~/.claude/skills/refactoring/scripts/verify-setup.sh \
  --source src/ \
  --coverage coverage/coverage-final.json
```

It prints a `✓ / ⚠ / ✗` checklist and three spot-check coverage rows. **Eyeball those rows** against files you know are tested / not tested — if the percentages contradict reality, your paths are mismatched and you should fix that before acting on any CRAP report.

## Once it's working — next steps

1. Commit the coverage config (`vitest.config.ts` / `jest.config.*` / `.nycrc.json`).
2. Add `coverage/` to `.gitignore` (the JSON file is a build artifact).
3. Consider wiring a CRAP gate into CI — see [`diagnostics/crap.md`](../diagnostics/crap.md#ci-gate-optional) for the ratchet-baseline recipe.
4. Re-read the [quadrants reference](../references/quadrants.md) — now that you have real coverage, the Quadrant A vs. B distinction becomes meaningful.

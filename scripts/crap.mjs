#!/usr/bin/env node
// crap.mjs — Join lizard per-function CC with Istanbul coverage, emit ranked CRAP report.
//
// Usage:
//   node crap.mjs <lizard.csv> <coverage-final.json> [--source-root <path>] > crap-report.json
//
// Lizard CSV columns (positional):
//   0 NLOC, 1 CCN, 2 tokens, 3 params, 4 length,
//   5 "location_id", 6 "file", 7 "name", 8 "long_name", 9 start, 10 end

import fs from "node:fs";
import path from "node:path";

const [lizardCsv, coverageJson, ...rest] = process.argv.slice(2);
if (!lizardCsv || !coverageJson) {
  console.error("usage: node crap.mjs <lizard.csv> <coverage-final.json> [--source-root PATH]");
  process.exit(2);
}
const sourceRootIdx = rest.indexOf("--source-root");
const sourceRoot = sourceRootIdx >= 0 ? path.resolve(rest[sourceRootIdx + 1]) : process.cwd();

const CRAP_BAD = 30;
const CC_IRREDEEMABLE = 30;

// --- Parse lizard CSV ---
// Lizard CSV is simple: no embedded quotes within fields we care about. Split on comma,
// respecting the one quoted field (we reassemble if we over-split).
function parseLizardRow(line) {
  const out = [];
  let cur = "", inQ = false;
  for (let i = 0; i < line.length; i++) {
    const c = line[i];
    if (c === '"') { inQ = !inQ; continue; }
    if (c === "," && !inQ) { out.push(cur); cur = ""; continue; }
    cur += c;
  }
  out.push(cur);
  return out;
}

const lizardRows = fs.readFileSync(lizardCsv, "utf8")
  .split("\n")
  .filter(l => l.trim() && !l.startsWith("NLOC") && !l.startsWith("Total"))
  .map(parseLizardRow)
  .filter(cols => cols.length >= 11)
  .map(cols => ({
    nloc: Number(cols[0]),
    cc: Number(cols[1]),
    tokens: Number(cols[2]),
    params: Number(cols[3]),
    length: Number(cols[4]),
    file: cols[6],
    name: cols[7],
    long_name: cols[8],
    start: Number(cols[9]),
    end: Number(cols[10]),
  }))
  .filter(r => r.name && r.name !== "(anonymous)"); // skip noise; comment to keep anons

// --- Parse Istanbul coverage ---
const cov = JSON.parse(fs.readFileSync(coverageJson, "utf8"));
// coverage-final.json is keyed by absolute file path. Each file has:
//   statementMap: { id: { start: {line,column}, end: {...} } }
//   s:            { id: hitCount }

function pctStatementsCoveredInRange(fileCov, startLine, endLine) {
  if (!fileCov || !fileCov.statementMap) return null;
  let total = 0, hit = 0;
  for (const [id, loc] of Object.entries(fileCov.statementMap)) {
    const s = loc.start?.line, e = loc.end?.line;
    if (s == null) continue;
    // statement overlaps the function range
    if (e >= startLine && s <= endLine) {
      total++;
      if ((fileCov.s?.[id] ?? 0) > 0) hit++;
    }
  }
  if (total === 0) return null; // no statements — treat as unknown
  return (hit / total) * 100;
}

// --- Build file-path index for coverage (handle abs vs rel paths) ---
const covByAbsPath = new Map();
for (const [k, v] of Object.entries(cov)) covByAbsPath.set(path.resolve(k), v);
function coverageForFile(lizardFile) {
  const abs = path.resolve(lizardFile);
  return covByAbsPath.get(abs) ?? null;
}

// --- Quadrant classifier ---
function quadrant(cc, covPct) {
  const highCC = cc > 10;
  const highCov = covPct != null && covPct >= 50;
  if (highCC && !highCov) return { q: "A", name: "Minefield" };
  if (highCC && highCov)  return { q: "B", name: "Fragile fortress" };
  if (!highCC && !highCov) return { q: "C", name: "Dark corner" };
  return { q: "D", name: "Healthy" };
}

// --- Pattern heuristics from lizard data ---
function patterns(row, covPct) {
  const p = [];
  if (row.cc >= 15) p.push("Nested Conditionals");
  if (row.params >= 4) p.push("Parameter Bloat");
  if (row.nloc >= 80) p.push("Long Body");
  if (row.tokens / Math.max(row.nloc, 1) > 8) p.push("Dense Logic");
  if (row.cc >= CC_IRREDEEMABLE) p.push("Irredeemable by coverage");
  return p;
}

// --- CRAP calc ---
function crap(cc, covPct) {
  const c = covPct == null ? 0 : covPct; // unknown → treat as 0%
  return Math.round((cc * cc * Math.pow(1 - c / 100, 3) + cc) * 10) / 10;
}

// --- Coverage mode detection ---
const covFileCount = covByAbsPath.size;
const coverageMode = covFileCount === 0 ? "missing" : "measured";

// --- Build candidates ---
const candidates = [];
const fileCovCache = new Map();
let functionsWithMeasuredCoverage = 0;
for (const r of lizardRows) {
  if (!fileCovCache.has(r.file)) fileCovCache.set(r.file, coverageForFile(r.file));
  const fileCov = fileCovCache.get(r.file);
  const covPct = fileCov ? pctStatementsCoveredInRange(fileCov, r.start, r.end) : null;
  if (covPct != null) functionsWithMeasuredCoverage++;
  const score = crap(r.cc, covPct);
  const { q, name } = quadrant(r.cc, covPct);
  candidates.push({
    file: path.relative(sourceRoot, r.file) || r.file,
    function: r.name,
    lines: `${r.start}-${r.end}`,
    metrics: {
      cc: r.cc,
      nloc: r.nloc,
      params: r.params,
      coverage_pct: covPct == null ? null : Math.round(covPct * 10) / 10,
      crap: score,
    },
    quadrant: q,
    quadrant_name: name,
    patterns: patterns(r, covPct),
  });
}

candidates.sort((a, b) => b.metrics.crap - a.metrics.crap);

// Id + flag
const flagged = [];
candidates.forEach((c, i) => {
  c.id = `CRAP-${String(i + 1).padStart(3, "0")}`;
  if (c.metrics.crap >= CRAP_BAD || c.metrics.cc >= CC_IRREDEEMABLE) flagged.push(c);
});

const byQ = { A: 0, B: 0, C: 0, D: 0 };
for (const c of candidates) byQ[c.quadrant]++;

const coveragePctMeasured = candidates.length === 0 ? 0
  : Math.round((functionsWithMeasuredCoverage / candidates.length) * 100);

const warnings = [];
if (coverageMode === "missing") {
  warnings.push("NO COVERAGE DATA — all functions treated as 0% covered. CRAP scores are upper-bound estimates; ranking is driven by CC alone. To get real CRAP: run tests with Istanbul coverage (e.g. `jest --coverage --coverageReporters=json`) and re-run with --coverage.");
} else if (coveragePctMeasured < 50) {
  warnings.push(`COVERAGE PARTIAL — only ${coveragePctMeasured}% of analyzed functions had matching coverage data. The rest defaulted to 0%. Check that the coverage file is fresh and the source paths match.`);
}

const report = {
  scan: {
    generated_at: new Date().toISOString(),
    source_root: sourceRoot,
    files_analyzed: new Set(lizardRows.map(r => r.file)).size,
    functions_analyzed: candidates.length,
    flagged_count: flagged.length,
    thresholds: { crap_bad: CRAP_BAD, cc_irredeemable: CC_IRREDEEMABLE },
    coverage: {
      mode: coverageMode,
      files_in_coverage_report: covFileCount,
      functions_with_measured_coverage: functionsWithMeasuredCoverage,
      functions_with_measured_coverage_pct: coveragePctMeasured,
    },
    warnings,
  },
  candidates: flagged,
  summary_by_quadrant: {
    A_minefield:        { count: byQ.A, action: "refactor first (under characterization tests), then test decomposed pieces" },
    B_fragile_fortress: { count: byQ.B, action: "refactor with existing tests as harness" },
    C_dark_corner:      { count: byQ.C, action: "add targeted tests, no refactor needed" },
    D_healthy:          { count: byQ.D, action: "none" },
  },
  all_candidates_truncated: candidates.length > flagged.length,
};

process.stdout.write(JSON.stringify(report, null, 2));

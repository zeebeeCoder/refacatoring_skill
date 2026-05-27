#!/usr/bin/env node
// long-functions.mjs — Join lizard per-function CC with per-file git churn. Rank by priority.
//
// Usage:
//   node long-functions.mjs <lizard.csv> <churn.tsv> [--source-root PATH]
//
// churn.tsv lines: "<abs-file>\t<commit_count>"

import fs from "node:fs";
import path from "node:path";

const [lizardCsv, churnTsv, ...rest] = process.argv.slice(2);
if (!lizardCsv || !churnTsv) {
  console.error("usage: node long-functions.mjs <lizard.csv> <churn.tsv> [--source-root PATH]");
  process.exit(2);
}
const rootIdx = rest.indexOf("--source-root");
const sourceRoot = rootIdx >= 0 ? path.resolve(rest[rootIdx + 1]) : process.cwd();

// --- Parse lizard CSV (same parser as crap.mjs) ---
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

const rows = fs.readFileSync(lizardCsv, "utf8")
  .split("\n")
  .filter(l => l.trim() && !l.startsWith("NLOC") && !l.startsWith("Total"))
  .map(parseLizardRow)
  .filter(c => c.length >= 11)
  .map(c => ({
    nloc: Number(c[0]),
    cc:   Number(c[1]),
    tokens: Number(c[2]),
    params: Number(c[3]),
    length: Number(c[4]),
    file: c[6],
    name: c[7],
    start: Number(c[9]),
    end:   Number(c[10]),
  }))
  .filter(r => r.name && r.name !== "(anonymous)");

// --- Churn table ---
const churn = new Map();
for (const line of fs.readFileSync(churnTsv, "utf8").split("\n")) {
  if (!line.trim()) continue;
  const [file, count] = line.split("\t");
  if (file && count) churn.set(path.resolve(file), Number(count));
}

// --- Pattern heuristics ---
function patterns(r) {
  const p = [];
  if (r.cc >= 15) p.push("Nested Conditionals");
  if (r.params >= 4) p.push("Parameter Bloat");
  if (r.nloc >= 80) p.push("Long Body");
  if (r.tokens / Math.max(r.nloc, 1) > 8) p.push("Dense Logic");
  return p;
}

// --- Tier by priority + nloc ---
function tier(priority, nloc) {
  if (priority > 50 || nloc > 30) return "CRITICAL";
  if (priority > 20 || nloc > 15) return "HIGH";
  if (priority > 10 || nloc > 6)  return "MEDIUM";
  return "LOW";
}

// Detect churn-dead mode: all churn values are 1 (e.g., post-rename repo with no history preserved,
// or not a git repo). Fall back to nloc × cc ranking so the formula doesn't collapse to a constant.
const churnValues = new Set(rows.map(r => churn.get(path.resolve(r.file)) ?? 1));
const churnDead = churnValues.size === 1 && churnValues.has(1);

const candidates = [];
for (const r of rows) {
  const absFile = path.resolve(r.file);
  const c = churn.get(absFile) ?? 1;
  // When churn is dead, drop it from the formula so long + complex functions still surface.
  const priority = churnDead
    ? Math.round((r.nloc * r.cc) / 10 * 10) / 10
    : Math.round((r.nloc * r.cc * c) / 100 * 10) / 10;
  candidates.push({
    file: path.relative(sourceRoot, absFile) || absFile,
    function: r.name,
    lines: `${r.start}-${r.end}`,
    metrics: {
      nloc: r.nloc,
      cc: r.cc,
      params: r.params,
      churn: c,
      priority,
    },
    tier: tier(priority, r.nloc),
    patterns: patterns(r),
  });
}

candidates.sort((a, b) => b.metrics.priority - a.metrics.priority);

const flagged = candidates.filter(c => c.tier !== "LOW");
flagged.forEach((c, i) => { c.id = `LONG-${String(i + 1).padStart(3, "0")}`; });

const byTier = { CRITICAL: 0, HIGH: 0, MEDIUM: 0, LOW: 0 };
for (const c of candidates) byTier[c.tier]++;

// Per-file nloc aggregate — answers "is this file too big?" even when individual functions look fine.
const fileNloc = new Map();
const fileFnCount = new Map();
for (const r of rows) {
  const rel = path.relative(sourceRoot, path.resolve(r.file)) || r.file;
  fileNloc.set(rel, (fileNloc.get(rel) ?? 0) + r.nloc);
  fileFnCount.set(rel, (fileFnCount.get(rel) ?? 0) + 1);
}
const topFilesBySize = Array.from(fileNloc.entries())
  .map(([file, nloc]) => ({ file, nloc, function_count: fileFnCount.get(file) }))
  .sort((a, b) => b.nloc - a.nloc)
  .slice(0, 15);

const warnings = [];
if (churnDead) {
  warnings.push("CHURN DATA UNAVAILABLE — all files report churn=1 (likely not a git repo, or --since window preceded all history). Ranking fell back to (nloc × cc); git-history weight did not contribute.");
}

const report = {
  scan: {
    generated_at: new Date().toISOString(),
    source_root: sourceRoot,
    files_analyzed: new Set(rows.map(r => r.file)).size,
    functions_analyzed: candidates.length,
    flagged_count: flagged.length,
    formula: churnDead
      ? "priority = (nloc × cc) / 10  [churn-dead fallback]"
      : "priority = (nloc × cc × churn) / 100",
    tier_thresholds: {
      CRITICAL: "priority > 50 OR nloc > 30",
      HIGH:     "priority > 20 OR nloc > 15",
      MEDIUM:   "priority > 10 OR nloc > 6",
    },
    warnings,
  },
  candidates: flagged,
  summary_by_tier: byTier,
  top_files_by_size: topFilesBySize,
};

process.stdout.write(JSON.stringify(report, null, 2));

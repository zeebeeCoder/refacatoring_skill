#!/usr/bin/env bash
# duplication.sh — Find structural duplication with jscpd, emit ranked JSON.
#
# Usage:
#   bash scripts/duplication.sh --source src/ [--min-lines 5] [--min-tokens 50] [--out dup.json]
set -euo pipefail

SOURCE=""
MIN_LINES=5
MIN_TOKENS=50
OUT=""

while [[ $# -gt 0 ]]; do
  case "$1" in
    --source)     SOURCE="$2"; shift 2 ;;
    --min-lines)  MIN_LINES="$2"; shift 2 ;;
    --min-tokens) MIN_TOKENS="$2"; shift 2 ;;
    --out)        OUT="$2"; shift 2 ;;
    -h|--help) sed -n '2,8p' "$0"; exit 0 ;;
    *) echo "unknown arg: $1" >&2; exit 2 ;;
  esac
done

[[ -z "$SOURCE" ]] && { echo "error: --source required" >&2; exit 2; }

# Duplication is a cross-file signal. A single-file scope can never detect cross-file dup.
# Warn loudly so the user doesn't mistake "zero dups" for "the code is DRY."
if [[ -f "$SOURCE" && ! -d "$SOURCE" ]]; then
  echo "⚠  --source is a single file. jscpd only detects duplication ACROSS files." >&2
  echo "   Zero-results from a single-file scope means the check is meaningless, not that the code is clean." >&2
  echo "   Pass a directory (e.g. --source src/) instead." >&2
  echo "" >&2
fi

command -v npx  >/dev/null || { echo "error: npx required (ships with node)" >&2; exit 127; }
command -v node >/dev/null || { echo "error: node ≥ 18 required" >&2; exit 127; }

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

echo "→ jscpd $SOURCE (min-lines=$MIN_LINES, min-tokens=$MIN_TOKENS)" >&2
npx --yes jscpd "$SOURCE" \
  --min-lines "$MIN_LINES" \
  --min-tokens "$MIN_TOKENS" \
  --silent \
  --reporters json \
  --output "$TMP" >/dev/null 2>&1 || true

JSCPD_JSON="$TMP/jscpd-report.json"
if [[ ! -f "$JSCPD_JSON" ]]; then
  echo "⚠  jscpd produced no report (often means zero duplicates found)" >&2
  echo '{"scan":{"files_analyzed":0,"duplicates_found":0},"candidates":[]}'
  exit 0
fi

SOURCE_ABS="$(cd "$(dirname "$SOURCE")"; pwd)/$(basename "$SOURCE")"
export SOURCE_ABS

REPORT="$(node -e '
  const fs = require("fs");
  const path = require("path");
  const root = process.env.SOURCE_ABS;
  const j = JSON.parse(fs.readFileSync(process.argv[1], "utf8"));
  const dups = j.duplicates || [];

  const candidates = dups.map((d, i) => {
    const aFile = path.relative(root, d.firstFile.name) || d.firstFile.name;
    const bFile = path.relative(root, d.secondFile.name) || d.secondFile.name;
    const lines = d.lines;
    const tokens = d.tokens;
    return {
      id: "DUP-" + String(i + 1).padStart(3, "0"),
      sites: [
        { file: aFile, lines: d.firstFile.start + "-" + d.firstFile.end },
        { file: bFile, lines: d.secondFile.start + "-" + d.secondFile.end },
      ],
      metrics: { lines, tokens },
      priority: lines, // jscpd often reports tokens=0 per-duplicate; rank by line length
      fragment: (d.fragment || "").split("\n").slice(0, 3).join("\n"),
    };
  });

  candidates.sort((a, b) => b.priority - a.priority);

  const report = {
    scan: {
      generated_at: new Date().toISOString(),
      source_root: root,
      files_analyzed: (j.statistics && j.statistics.total && j.statistics.total.sources) || 0,
      duplicates_found: candidates.length,
      thresholds: { min_lines: Number(process.env.MIN_LINES), min_tokens: Number(process.env.MIN_TOKENS) },
    },
    candidates,
  };
  process.stdout.write(JSON.stringify(report, null, 2));
' "$JSCPD_JSON")"
export MIN_LINES MIN_TOKENS

if [[ -n "$OUT" ]]; then
  echo "$REPORT" > "$OUT"
  echo "→ wrote $OUT" >&2
else
  echo "$REPORT"
fi

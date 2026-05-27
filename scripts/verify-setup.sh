#!/usr/bin/env bash
# verify-setup.sh — Preflight check before running CRAP in a project.
#
# Confirms: lizard + node present, coverage file exists AND is Istanbul-shaped,
# shows a sample per-function coverage row. Run this BEFORE trusting a CRAP report
# in a fresh checkout — catches reportOnFailure, wrong-provider, and path-mismatch
# failures in one shot.
#
# Usage:
#   bash scripts/verify-setup.sh --source src/ [--coverage coverage/coverage-final.json]
set -euo pipefail

SOURCE=""
COVERAGE=""

while [[ $# -gt 0 ]]; do
  case "$1" in
    --source)   SOURCE="$2"; shift 2 ;;
    --coverage) COVERAGE="$2"; shift 2 ;;
    -h|--help) sed -n '2,12p' "$0"; exit 0 ;;
    *) echo "unknown arg: $1" >&2; exit 2 ;;
  esac
done

PASS=0
FAIL=0
WARN=0
ok()   { echo "✓ $*"; PASS=$((PASS+1)); }
bad()  { echo "✗ $*"; FAIL=$((FAIL+1)); }
warn() { echo "⚠  $*"; WARN=$((WARN+1)); }

echo "=== refactoring skill — setup check ==="
echo ""

# 1. node
if command -v node >/dev/null; then
  NODE_V="$(node -v)"
  if [[ "${NODE_V#v}" < "18" ]]; then
    bad "node ${NODE_V} — need ≥ 18"
  else
    ok  "node ${NODE_V}"
  fi
else
  bad "node not installed"
fi

# 2. lizard
if command -v lizard >/dev/null; then
  ok "lizard $(lizard --version 2>&1 | head -1 | awk '{print $NF}')"
else
  bad "lizard not installed  →  pip install lizard"
fi

# 3. git (optional — for long-functions + coupling churn)
if command -v git >/dev/null && git rev-parse --git-dir >/dev/null 2>&1; then
  ok "git repo (churn + coupling will work)"
else
  warn "not a git repo — long-functions churn will default to 1; coupling won't run"
fi

# 4. source
if [[ -z "$SOURCE" ]]; then
  warn "no --source given; skipping source checks"
else
  if [[ -e "$SOURCE" ]]; then
    ok "source path exists: $SOURCE"
  else
    bad "source not found: $SOURCE  (tip: run this script from the repo root)"
  fi
fi

# 5. coverage file — the full check
if [[ -z "$COVERAGE" ]]; then
  for p in coverage/coverage-final.json ./coverage-final.json; do
    [[ -f "$p" ]] && COVERAGE="$p" && break
  done
fi

if [[ -z "$COVERAGE" || ! -f "$COVERAGE" ]]; then
  warn "no coverage file — CRAP will run in degraded (CC-only) mode"
  echo "     see setup/coverage.md for how to generate one"
else
  ok "coverage file: $COVERAGE"

  # shape check — must be Istanbul (statementMap + s per file)
  SHAPE=$(node -e '
    try {
      const c = require(require("path").resolve(process.argv[1]));
      const keys = Object.keys(c);
      if (keys.length === 0) { console.log("EMPTY"); process.exit(0); }
      const first = c[keys[0]];
      if (!first.statementMap || !first.s) { console.log("NOT_ISTANBUL"); process.exit(0); }
      const stmts = Object.keys(first.statementMap).length;
      console.log("OK|" + keys.length + "|" + stmts);
    } catch (e) { console.log("ERR|" + e.message); }
  ' "$COVERAGE")

  case "$SHAPE" in
    OK\|*)
      FILES=$(echo "$SHAPE" | cut -d'|' -f2)
      STMTS=$(echo "$SHAPE" | cut -d'|' -f3)
      ok "Istanbul shape — $FILES files, $STMTS statements in first file"
      ;;
    EMPTY)
      bad "coverage file has zero files — likely 'reportOnFailure: false' swallowed it (failing tests suppress the write in Vitest)"
      ;;
    NOT_ISTANBUL)
      bad "coverage file is NOT Istanbul — likely V8 provider. Switch to @vitest/coverage-istanbul"
      ;;
    ERR\|*)
      bad "coverage file unreadable: ${SHAPE#ERR|}"
      ;;
  esac

  # freshness — compare mtime to newest source file
  if [[ -n "$SOURCE" && -e "$SOURCE" ]]; then
    COV_MTIME=$(stat -f %m "$COVERAGE" 2>/dev/null || stat -c %Y "$COVERAGE" 2>/dev/null || echo 0)
    NEWEST_SRC=$(find "$SOURCE" -type f \( -name '*.ts' -o -name '*.tsx' -o -name '*.js' -o -name '*.jsx' \) \
      -not -path '*/node_modules/*' -print0 2>/dev/null \
      | xargs -0 stat -f %m 2>/dev/null | sort -rn | head -1)
    if [[ -n "$NEWEST_SRC" && "$NEWEST_SRC" -gt "$COV_MTIME" ]]; then
      AGE_MIN=$(( (NEWEST_SRC - COV_MTIME) / 60 ))
      warn "coverage is stale — source modified $AGE_MIN min after last coverage run"
    else
      ok "coverage freshness OK"
    fi
  fi

  # spot-check — show three random files + their coverage % so user can eyeball
  echo ""
  echo "--- spot-check: 3 files from the coverage report ---"
  echo "    (eyeball these — if files you KNOW are tested show 0%,"
  echo "     or files you KNOW aren't tested show 100%, paths are mismatched)"
  echo ""
  node -e '
    const c = require(require("path").resolve(process.argv[1]));
    const keys = Object.keys(c).sort();
    const pick = [keys[0], keys[Math.floor(keys.length/2)], keys[keys.length-1]].filter(Boolean);
    for (const f of pick) {
      const s = c[f].s || {};
      const total = Object.keys(s).length;
      const hit   = Object.values(s).filter(n => n > 0).length;
      const pct   = total ? Math.round(hit/total*100) : 0;
      console.log("    " + String(pct).padStart(3) + "%  " + f);
    }
  ' "$COVERAGE"
fi

echo ""
echo "=== result: $PASS passed · $WARN warnings · $FAIL failed ==="
[[ $FAIL -gt 0 ]] && exit 1
exit 0

#!/usr/bin/env bash
# run-crap.sh — one-command CRAP audit.
#
# Usage:
#   bash scripts/run-crap.sh --source src/ [--coverage coverage/coverage-final.json] [--out crap-report.json]
#
# Requires: lizard (pip install lizard), node ≥ 18.
# Coverage file is optional; if absent, all functions are treated as 0% covered.
set -euo pipefail

SOURCE=""
COVERAGE=""
OUT=""
SCC_PREFILTER=""

while [[ $# -gt 0 ]]; do
  case "$1" in
    --source)       SOURCE="$2"; shift 2 ;;
    --coverage)     COVERAGE="$2"; shift 2 ;;
    --out)          OUT="$2"; shift 2 ;;
    --prefilter)    SCC_PREFILTER="1"; shift 1 ;;
    -h|--help)
      sed -n '2,12p' "$0"; exit 0 ;;
    *) echo "unknown arg: $1" >&2; exit 2 ;;
  esac
done

[[ -z "$SOURCE" ]]  && { echo "error: --source required" >&2; exit 2; }
[[ ! -d "$SOURCE" && ! -f "$SOURCE" ]] && { echo "error: source not found: $SOURCE" >&2; exit 2; }

command -v lizard >/dev/null || { echo "error: lizard not installed. pip install lizard" >&2; exit 127; }
command -v node   >/dev/null || { echo "error: node ≥ 18 required" >&2; exit 127; }

SCRIPT_DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" && pwd )"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

CC_CSV="$TMP/cc.csv"

# --- 1. Lizard pass ---
if [[ -n "$SCC_PREFILTER" ]] && command -v scc >/dev/null; then
  echo "→ scc prefilter" >&2
  HOT="$(scc --by-file --format json "$SOURCE" \
    | node -e 'const d=JSON.parse(require("fs").readFileSync(0,"utf8")); d.flatMap(x=>x.Files).filter(f=>f.Complexity>=50||f.Code>=200).forEach(f=>console.log(f.Location))')"
  if [[ -n "$HOT" ]]; then
    echo "$HOT" | xargs lizard --csv > "$CC_CSV" 2>/dev/null || true
  else
    : > "$CC_CSV"
  fi
else
  echo "→ lizard $SOURCE" >&2
  lizard --csv "$SOURCE" > "$CC_CSV" 2>/dev/null || true
fi

LINES=$(wc -l < "$CC_CSV" | tr -d ' ')
echo "   $LINES functions measured" >&2

# --- 2. Coverage (optional but strongly recommended) ---
if [[ -z "$COVERAGE" ]]; then
  # try common defaults, walking up from source to find a coverage file
  SEARCH_DIR="$SOURCE"
  [[ -f "$SEARCH_DIR" ]] && SEARCH_DIR="$(dirname "$SEARCH_DIR")"
  SEARCH_DIR="$(cd "$SEARCH_DIR"; pwd)"
  while [[ "$SEARCH_DIR" != "/" && -z "$COVERAGE" ]]; do
    for p in "$SEARCH_DIR/coverage/coverage-final.json" "$SEARCH_DIR/coverage-final.json"; do
      [[ -f "$p" ]] && COVERAGE="$p" && break
    done
    SEARCH_DIR="$(dirname "$SEARCH_DIR")"
  done
fi

if [[ -z "$COVERAGE" || ! -f "$COVERAGE" ]]; then
  echo "" >&2
  echo "⚠  NO COVERAGE FILE FOUND" >&2
  echo "   Without coverage, CRAP degrades to CC-only ranking — scores are upper-bound." >&2
  # Try to detect test framework and suggest the right command
  PKG_DIR="$SOURCE"
  [[ -f "$PKG_DIR" ]] && PKG_DIR="$(dirname "$PKG_DIR")"
  while [[ "$PKG_DIR" != "/" && ! -f "$PKG_DIR/package.json" ]]; do
    PKG_DIR="$(dirname "$PKG_DIR")"
  done
  if [[ -f "$PKG_DIR/package.json" ]]; then
    if grep -q '"vitest"' "$PKG_DIR/package.json" 2>/dev/null; then
      echo "   Detected Vitest. To generate coverage:" >&2
      echo "     cd $PKG_DIR && npx vitest run --coverage.provider=istanbul --coverage.reporter=json" >&2
    elif grep -q '"jest"' "$PKG_DIR/package.json" 2>/dev/null; then
      echo "   Detected Jest. To generate coverage:" >&2
      echo "     cd $PKG_DIR && npx jest --coverage --coverageReporters=json" >&2
    elif grep -q '"mocha"' "$PKG_DIR/package.json" 2>/dev/null; then
      echo "   Detected Mocha. Use nyc for coverage:" >&2
      echo "     cd $PKG_DIR && npx nyc --reporter=json npx mocha" >&2
    else
      echo "   Generate Istanbul coverage-final.json with your test runner, then pass --coverage." >&2
    fi
  else
    echo "   Generate Istanbul coverage-final.json with your test runner, then pass --coverage." >&2
  fi
  echo "" >&2
  echo "   Full setup guide: $SCRIPT_DIR/../setup/coverage.md" >&2
  echo "" >&2
  echo '{}' > "$TMP/cov.json"
  COVERAGE="$TMP/cov.json"
else
  # Warn if coverage is stale (older than the newest source file in scope)
  COV_MTIME=$(stat -f %m "$COVERAGE" 2>/dev/null || stat -c %Y "$COVERAGE" 2>/dev/null || echo 0)
  NEWEST_SRC=$(find "$SOURCE" -type f \( -name '*.ts' -o -name '*.tsx' -o -name '*.js' -o -name '*.jsx' \) -not -path '*/node_modules/*' -print0 2>/dev/null \
    | xargs -0 stat -f %m 2>/dev/null | sort -rn | head -1)
  if [[ -n "$NEWEST_SRC" && "$NEWEST_SRC" -gt "$COV_MTIME" ]]; then
    AGE_MIN=$(( (NEWEST_SRC - COV_MTIME) / 60 ))
    echo "⚠  coverage file is stale — source modified ${AGE_MIN} min after last coverage run" >&2
    echo "   re-run tests before trusting CRAP scores" >&2
  fi
  echo "→ coverage: $COVERAGE" >&2
fi

# --- 3. Joiner ---
REPORT="$(node "$SCRIPT_DIR/crap.mjs" "$CC_CSV" "$COVERAGE" --source-root "$SOURCE")"

if [[ -n "$OUT" ]]; then
  echo "$REPORT" > "$OUT"
  echo "→ wrote $OUT" >&2
else
  echo "$REPORT"
fi

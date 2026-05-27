#!/usr/bin/env bash
# long-functions.sh — Rank long functions by (nloc × cc × churn).
#
# Usage:
#   bash scripts/long-functions.sh --source src/ [--since "6 months ago"] [--out long.json]
set -euo pipefail

SOURCE=""
SINCE="6 months ago"
OUT=""

while [[ $# -gt 0 ]]; do
  case "$1" in
    --source) SOURCE="$2"; shift 2 ;;
    --since)  SINCE="$2"; shift 2 ;;
    --out)    OUT="$2"; shift 2 ;;
    -h|--help) sed -n '2,8p' "$0"; exit 0 ;;
    *) echo "unknown arg: $1" >&2; exit 2 ;;
  esac
done

[[ -z "$SOURCE" ]] && { echo "error: --source required" >&2; exit 2; }
[[ ! -e "$SOURCE" ]] && { echo "error: source not found: $SOURCE" >&2; exit 2; }

command -v lizard >/dev/null || { echo "error: lizard not installed. pip install lizard" >&2; exit 127; }
command -v node   >/dev/null || { echo "error: node ≥ 18 required" >&2; exit 127; }

SCRIPT_DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" && pwd )"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

CC_CSV="$TMP/cc.csv"
CHURN="$TMP/churn.tsv"

echo "→ lizard $SOURCE" >&2
lizard --csv "$SOURCE" > "$CC_CSV" 2>/dev/null || true

# Churn per file — extract unique abs paths from lizard CSV, then git log count each
echo "→ computing churn since \"$SINCE\"" >&2
if git -C "$(dirname "$SOURCE")" rev-parse --git-dir >/dev/null 2>&1; then
  # Lizard column 7 (1-indexed) is the quoted file path
  awk -F'","' 'NF>=8 {gsub(/"/,"",$2); print $2}' "$CC_CSV" | sort -u | while read -r f; do
    [[ -z "$f" ]] && continue
    n=$(git log --oneline --follow --since="$SINCE" -- "$f" 2>/dev/null | wc -l | tr -d ' ')
    printf "%s\t%s\n" "$f" "$n"
  done > "$CHURN"
else
  echo "⚠  not a git repo — churn set to 1 for all files" >&2
  awk -F'","' 'NF>=8 {gsub(/"/,"",$2); print $2"\t1"}' "$CC_CSV" | sort -u > "$CHURN"
fi

REPORT="$(node "$SCRIPT_DIR/long-functions.mjs" "$CC_CSV" "$CHURN" --source-root "$SOURCE")"

if [[ -n "$OUT" ]]; then
  echo "$REPORT" > "$OUT"
  echo "→ wrote $OUT" >&2
else
  echo "$REPORT"
fi

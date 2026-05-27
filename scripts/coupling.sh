#!/usr/bin/env bash
# coupling.sh — Detect Shotgun Surgery + Divergent Change from git history.
#
# Usage:
#   bash scripts/coupling.sh [--repo PATH] [--since "6 months ago"] [--out coupling.json]
set -euo pipefail

REPO="."
SINCE="6 months ago"
OUT=""
PATHSPEC=""

while [[ $# -gt 0 ]]; do
  case "$1" in
    --repo)      REPO="$2"; shift 2 ;;
    --since)     SINCE="$2"; shift 2 ;;
    --pathspec)  PATHSPEC="$2"; shift 2 ;;
    --out)       OUT="$2"; shift 2 ;;
    -h|--help) sed -n '2,7p' "$0"; exit 0 ;;
    *) echo "unknown arg: $1" >&2; exit 2 ;;
  esac
done

command -v node >/dev/null || { echo "error: node ≥ 18 required" >&2; exit 127; }
git -C "$REPO" rev-parse --git-dir >/dev/null 2>&1 || { echo "error: not a git repo: $REPO" >&2; exit 2; }

SCRIPT_DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" && pwd )"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
NDJSON="$TMP/commits.ndjson"

echo "→ git log --since=\"$SINCE\" in $REPO" >&2

# Dump commits: each commit = hash + subject + file list. Convert to NDJSON via awk/python-free shell.
# Format: %x1e = record sep, %x1f = field sep inside record
git -C "$REPO" log --since="$SINCE" --no-merges \
    --pretty=format:'%x1e%H%x1f%s' --name-only ${PATHSPEC:+-- "$PATHSPEC"} \
  | node -e '
    const chunks = require("fs").readFileSync(0, "utf8").split("\x1e").filter(Boolean);
    for (const ch of chunks) {
      const lines = ch.split("\n");
      const [hash, subject] = lines[0].split("\x1f");
      const files = lines.slice(1).map(s => s.trim()).filter(Boolean);
      if (!files.length) continue;
      process.stdout.write(JSON.stringify({ hash, subject, files }) + "\n");
    }
  ' > "$NDJSON"

COMMITS=$(wc -l < "$NDJSON" | tr -d ' ')
echo "   $COMMITS commits with file changes" >&2

REPO_ABS="$(cd "$REPO"; pwd)"
REPORT="$(node "$SCRIPT_DIR/coupling.mjs" "$NDJSON" --source-root "$REPO_ABS")"

if [[ -n "$OUT" ]]; then
  echo "$REPORT" > "$OUT"
  echo "→ wrote $OUT" >&2
else
  echo "$REPORT"
fi

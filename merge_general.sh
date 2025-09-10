#!/usr/bin/env bash
set -euo pipefail
shopt -s nullglob

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
WGS_DIR="$(dirname "$SCRIPT_DIR")"
OUT="${WGS_DIR}/general_summary.tsv"

FILES=()
for d in "$WGS_DIR"/*/; do
  s="$(basename "$d")"
  [[ "$s" == "Project1" ]] && continue
  f="${d%/}/${s}_general.tsv"
  [[ -f "$f" ]] && FILES+=("$f")
done

if (( ${#FILES[@]} == 0 )); then
  echo "No *_general.tsv files found under $WGS_DIR"
  exit 1
fi

# Write header from the first file, then append all data rows
{
  head -n 1 "${FILES[0]}"
  for f in "${FILES[@]}"; do
    tail -n +2 "$f"
  done
} > "$OUT"

echo "Merged ${#FILES[@]} files into $OUT"


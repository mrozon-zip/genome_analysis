#!/usr/bin/env bash
set -euo pipefail
shopt -s nullglob

# Paths
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
WGS_DIR="$(dirname "$SCRIPT_DIR")"   # /Users/krzysztofmrozik/Desktop/IBPRS/WGS
OUT_TSV="${WGS_DIR}/crispr_summary.tsv"

echo "Strain	CRISPR" > "$OUT_TSV"

# Loop all top-level strain dirs in WGS (skip Project1, non-dirs)
for STRAIN_DIR in "$WGS_DIR"/*/; do
  STRAIN="$(basename "$STRAIN_DIR")"
  [[ "$STRAIN" == "Project1" ]] && continue

  ANNO_DIR="${STRAIN_DIR%/}/${STRAIN}_bakta_annotation"
  [[ -d "$ANNO_DIR" ]] || { echo "Skipping ${STRAIN} (no ${ANNO_DIR})"; continue; }

  # Prefer <strain>.fna; otherwise take first *.fna
  FNA_CAND="${ANNO_DIR}/${STRAIN}.fna"
  if [[ -f "$FNA_CAND" ]]; then
    FNA="$FNA_CAND"
  else
    FNAS=( "${ANNO_DIR}"/*.fna )
    [[ ${#FNAS[@]} -gt 0 ]] || { echo "Skipping ${STRAIN} (no .fna in ${ANNO_DIR})"; continue; }
    FNA="${FNAS[0]}"
  fi

  CRISPR_GFF="${ANNO_DIR}/${STRAIN}_crispr.gff"

  echo "[$STRAIN] running minced on $(basename "$FNA")"
  minced -gff "$FNA" "$CRISPR_GFF"

  # Count CRISPR arrays; grep returns nonzero if no match, so guard with || true
  CRISPR_COUNT=0
  if [[ -s "$CRISPR_GFF" ]]; then
    CRISPR_COUNT="$(grep -c -w 'CRISPR' "$CRISPR_GFF" || true)"
  fi

  echo -e "${STRAIN}\t${CRISPR_COUNT}" >> "$OUT_TSV"
done

echo "Wrote: $OUT_TSV"


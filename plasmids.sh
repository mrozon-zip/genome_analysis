#!/usr/bin/env bash
set -euo pipefail
shopt -s nullglob

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
WGS_DIR="$(dirname "$SCRIPT_DIR")"
OUT="${WGS_DIR}/plasmid_summary.tsv"

echo -e "Strain\tPlasmids (Ranging size in Kb)" > "$OUT"

for STRAIN_DIR in "$WGS_DIR"/*/; do
  STRAIN="$(basename "$STRAIN_DIR")"
  [[ "$STRAIN" == "Project1" ]] && continue

  ANNO_DIR="${STRAIN_DIR%/}/${STRAIN}_bakta_annotation"
  [[ -d "$ANNO_DIR" ]] || { echo "Skipping $STRAIN (no $ANNO_DIR)"; continue; }

  FNA="${ANNO_DIR}/${STRAIN}.fna"
  [[ -f "$FNA" ]] || { echo "Skipping $STRAIN (no $FNA)"; continue; }

  OUTDIR="${ANNO_DIR}/${STRAIN}_mob"
  LOGFILE="${ANNO_DIR}/${STRAIN}_mob.log"

  echo "[$STRAIN] Running mob_recon..."
  mob_recon -i "$FNA" -o "$OUTDIR" --force >"$LOGFILE" 2>&1
  RESULT="${OUTDIR}/mobtyper_results.txt"
  if [[ ! -f "$RESULT" ]]; then
    echo -e "${STRAIN}\t0 (NA)" >> "$OUT"
    continue
  fi

  # Find index of the 'size' column in the header
  SIZE_COL=$(head -n1 "$RESULT" | tr '\t' '\n' | awk '$1=="size"{print NR; exit}')
  if [[ -z "$SIZE_COL" ]]; then
    echo -e "${STRAIN}\t0 (NA)" >> "$OUT"
    continue
  fi

  # Extract that column (skip header), filter numeric only
  SIZES_BP=$(tail -n +2 "$RESULT" | awk -F'\t' -v col="$SIZE_COL" '{if ($col ~ /^[0-9]+$/) print $col}')
  COUNT=$(echo "$SIZES_BP" | grep -c . || true)

  if [[ "$COUNT" -eq 0 ]]; then
    echo -e "${STRAIN}\t0 (NA)" >> "$OUT"
    continue
  fi

  # Convert to Kb, round to 1 decimal, strip trailing .0
  SIZES_KB=$(echo "$SIZES_BP" | awk '{kb=$1/1000; printf "%.1f\n", kb}')
  MIN=$(echo "$SIZES_KB" | sort -n | head -n1 | sed 's/\.0$//')
  MAX=$(echo "$SIZES_KB" | sort -n | tail -n1 | sed 's/\.0$//')

  echo -e "${STRAIN}\t${COUNT} (${MIN} - ${MAX})" >> "$OUT"
done

echo "Wrote $OUT"


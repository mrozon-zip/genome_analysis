#!/usr/bin/env bash
set -euo pipefail
shopt -s nullglob

# Absolute path to this script
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# WGS is the parent folder of Project1
WGS_DIR="$(dirname "$SCRIPT_DIR")"

echo "WGS_DIR: $WGS_DIR"

# Loop over each immediate subfolder in WGS (candidate strains)
for STRAIN_DIR in "$WGS_DIR"/*/; do
  STRAIN="$(basename "$STRAIN_DIR")"

  # skip non-strain folders like Project1, PDFs, etc.
  if [[ "$STRAIN" == "Project1" ]]; then
    continue
  fi

  ANNO_DIR="${STRAIN_DIR%/}/${STRAIN}_bakta_annotation"
  OUTFILE="${STRAIN_DIR%/}/${STRAIN}_general.tsv"

  if [[ ! -d "$ANNO_DIR" ]]; then
    echo "Skipping ${STRAIN} (no annotation folder: ${ANNO_DIR})"
    continue
  fi

  # Try to locate key files (take the first match of each)
  GFFS=("$ANNO_DIR"/*.gff3)
  FAAS=("$ANNO_DIR"/*.faa)
  FNAS=("$ANNO_DIR"/*.fna)

  if (( ${#GFFS[@]} == 0 || ${#FAAS[@]} == 0 || ${#FNAS[@]} == 0 )); then
    echo "Skipping ${STRAIN} (missing required files in ${ANNO_DIR})"
    echo "  Found GFF3: ${#GFFS[@]}, FAA: ${#FAAS[@]}, FNA: ${#FNAS[@]}"
    continue
  fi

  GFF="${GFFS[0]}"
  FAA="${FAAS[0]}"
  FNA="${FNAS[0]}"

  echo "Processing ${STRAIN}"
  echo "  GFF3: $GFF"
  echo "  FAA : $FAA"
  echo "  FNA : $FNA"

  python3 - <<PY > "$OUTFILE"
import re

def fasta_gc_len(fp):
    L=0; GC=0; seq=""
    with open(fp) as f:
        for line in f:
            if line.startswith(">"):
                if seq:
                    L+=len(seq); GC+=sum(c in "GCgc" for c in seq)
                    seq=""
            else:
                seq+=line.strip()
        if seq:
            L+=len(seq); GC+=sum(c in "GCgc" for c in seq)
    return L, 100.0*GC/L if L else 0.0

def count_gff_feats(fp):
    cds=tRNA=rRNA=0
    with open(fp) as f:
        for l in f:
            if l.startswith("#"): continue
            parts=l.strip().split("\t")
            if len(parts)<3: continue
            t=parts[2].lower()
            if t=="cds": cds+=1
            elif t=="trna": tRNA+=1
            elif t in ("rrna","5s_rrna","16s_rrna","23s_rrna"): rRNA+=1
    return cds,tRNA,rRNA

def count_proteins(fp):
    hyp=total=0
    with open(fp) as f:
        for l in f:
            if l.startswith(">"):
                total+=1
                if re.search(r"\bhypothetical protein\b", l, re.I):
                    hyp+=1
    func = total - hyp
    return total,hyp,func

strain = "${STRAIN}"
fna="${FNA}"
gff="${GFF}"
faa="${FAA}"

L,GC = fasta_gc_len(fna)
cds,trna,rrna = count_gff_feats(gff)
proteins,hyp,func = count_proteins(faa)

hyp_pct = round(100*hyp/max(proteins,1), 1)
func_pct = round(100*func/max(proteins,1), 1)

print("strain\tlength_bp\tGC%\tCDS\ttRNA\trRNA\tproteins\thypothetical\tfunctional\thypothetical_%\tfunctional_%")
print(f"{strain}\t{L}\t{round(GC,3)}\t{cds}\t{trna}\t{rrna}\t{proteins}\t{hyp}\t{func}\t{hyp_pct}\t{func_pct}")
PY

  echo "Wrote ${OUTFILE}"
done

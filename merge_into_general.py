#!/usr/bin/env python3
import pandas as pd
from pathlib import Path

# Paths
proj = Path(__file__).resolve().parent
wgs  = proj.parent

general_fp = wgs / "general_summary.tsv"
crispr_fp  = wgs / "crispr_summary.tsv"
plasmid_fp = wgs / "plasmid_summary.tsv"

# Load
def read_tsv(p: Path) -> pd.DataFrame:
    if not p.exists():
        raise FileNotFoundError(f"Missing file: {p}")
    return pd.read_csv(p, sep="\t")

df_general = read_tsv(general_fp)
df_crispr  = read_tsv(crispr_fp)
df_plasmid = read_tsv(plasmid_fp)

# Normalize strain key (handle 'strain' vs 'Strain', spaces/case)
def normalize_strain_col(df: pd.DataFrame) -> pd.DataFrame:
    cols = {c: c.strip() for c in df.columns}
    df = df.rename(columns=cols)
    key = None
    for cand in ["Strain", "strain", "STRAIN"]:
        if cand in df.columns:
            key = cand
            break
    if key is None:
        raise ValueError(f"No 'Strain' column in: {list(df.columns)}")
    # create a normalized key (string, stripped, lower) for safe joins
    df["_join_key"] = df[key].astype(str).str.strip().str.lower()
    return df, key

df_general, key_general = normalize_strain_col(df_general)
df_crispr,  key_crispr  = normalize_strain_col(df_crispr)
df_plasmid, key_plasmid = normalize_strain_col(df_plasmid)

# Select/rename columns to merge
# We accept both exact and slightly varied headers
def pick_crispr_cols(df: pd.DataFrame) -> pd.DataFrame:
    cands = [c for c in df.columns if c.strip().lower() == "crispr"]
    if not cands:
        raise ValueError("CRISPR column not found in crispr_summary.tsv")
    return df[["_join_key", cands[0]]].rename(columns={cands[0]: "CRISPR"})

def pick_plasmid_cols(df: pd.DataFrame) -> pd.DataFrame:
    # look for the header used earlier
    preferred = "Plasmids (Ranging size in Kb)"
    if preferred in df.columns:
        return df[["_join_key", preferred]].rename(columns={preferred: "Plasmids (Ranging size in Kb)"})
    # fallback: try to find a column that starts with 'Plasmid' and contains 'range'
    for c in df.columns:
        lc = c.strip().lower()
        if lc.startswith("plasmid") or "plasmid" in lc:
            return df[["_join_key", c]].rename(columns={c: "Plasmids (Ranging size in Kb)"})
    raise ValueError("Plasmid summary column not found in plasmid_summary.tsv")

df_crispr_keep  = pick_crispr_cols(df_crispr).drop_duplicates("_join_key", keep="first")
df_plasmid_keep = pick_plasmid_cols(df_plasmid).drop_duplicates("_join_key", keep="first")

# Merge (left-join into general)
merged = df_general.merge(df_crispr_keep,  on="_join_key", how="left")
merged = merged.merge(df_plasmid_keep, on="_join_key", how="left")

# Restore original general columns order and append new ones
original_cols = [c for c in df_general.columns if c != "_join_key"]
append_cols   = ["CRISPR", "Plasmids (Ranging size in Kb)"]
final_cols    = original_cols + [c for c in append_cols if c in merged.columns]
out_df        = merged[final_cols].copy()

# Write backup and overwrite general_summary.tsv
backup_fp = wgs / "general_summary.backup.tsv"
general_fp.replace(backup_fp) if general_fp.exists() else None
out_df.to_csv(general_fp, sep="\t", index=False)

print(f"Updated: {general_fp}")
print(f"Backup  : {backup_fp}")


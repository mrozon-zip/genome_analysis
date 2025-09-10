#!/usr/bin/env python3
import pandas as pd
from pathlib import Path

wgs = Path(__file__).resolve().parents[1]
inp = wgs / "general_summary.tsv"
out = wgs / "general_table.tex"

df = pd.read_csv(inp, sep="\t")

# --- Transformations ---
# Convert length_bp to Mb with 2 decimals
if "length_bp" in df.columns:
    df["Chromosome length (Mb)"] = (df["length_bp"] / 1e6).round(2)

# Round % columns to 1 decimal
for col in ["GC%", "hypothetical_%", "functional_%"]:
    if col in df.columns:
        df[col] = df[col].round(1)

# Compute functional if not present
if "functional" not in df.columns and {"proteins","hypothetical"} <= set(df.columns):
    df["functional"] = df["proteins"] - df["hypothetical"]

# --- Rename columns for LaTeX ---
rename_map = {
    "strain": "Strain",
    "GC%": "GC \\%",
    "CDS": "CDS",
    "tRNA": "tRNA",
    "rRNA": "rRNA",
    "proteins": "Proteins",
    "hypothetical": "Hypothetical",
    "functional": "Functional",
    "hypothetical_%": "Hypothetical \\%",
    "functional_%": "Functional \\%",
    "Chromosome length (Mb)": "Chromosome length (Mb)",
    "CRISPR": "CRISPR",
    "Plasmids (Ranging size in Kb)": "Plasmids (Ranging size in Kb)"
}
df = df.rename(columns=rename_map)

# --- Column order ---
desired = [
    "Strain","Chromosome length (Mb)","GC \\%","CDS","tRNA","rRNA",
    "Proteins","Hypothetical","Functional","Hypothetical \\%","Functional \\%",
    "CRISPR","Plasmids (Ranging size in Kb)"
]
df = df[[c for c in desired if c in df.columns]]

# --- Formatting: strip trailing zeros ---
for col in df.columns:
    if col == "Chromosome length (Mb)":
        df[col] = df[col].map(lambda v: f"{v:.2f}".rstrip("0").rstrip(".") if pd.notnull(v) else v)
    elif col in ["GC \\%","Hypothetical \\%","Functional \\%"]:
        df[col] = df[col].map(lambda v: f"{v:.1f}".rstrip("0").rstrip(".") if pd.notnull(v) else v)

# --- Export ---
latex = df.to_latex(
    index=False,
    escape=False,   # allow \% in headers
    caption="General genome and mobilome features of analyzed strains.",
    label="tab:general_mobilome",
    longtable=False,
    na_rep="--",
    bold_rows=False,
)

out.write_text(latex)
print(f"Wrote: {out}")


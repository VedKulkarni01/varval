#!/usr/bin/env bash
#SBATCH --job-name=bwa_index
#SBATCH --partition=short
#SBATCH --cpus-per-task=1
#SBATCH --mem=16G
#SBATCH --time=03:00:00
#SBATCH --output=/scratch/%u/varval/logs/bwa_index_%j.log
set -euo pipefail
command -v bwa >/dev/null || { echo "bwa not found: submit from a shell with the varval env active"; exit 1; }
cd /scratch/$USER/varval/refs
FA=GCA_000001405.15_GRCh38_no_alt_analysis_set.fna
[ -f $FA ] || gunzip -k $FA.gz
time bwa index $FA
ls -lh $FA*
echo "== finished"

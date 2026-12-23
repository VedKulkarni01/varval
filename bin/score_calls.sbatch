#!/usr/bin/env bash
#SBATCH --job-name=score
#SBATCH --partition=short
#SBATCH --cpus-per-task=4
#SBATCH --mem=16G
#SBATCH --time=01:00:00
#SBATCH --output=/scratch/%u/varval/logs/score_%j.log
set -euo pipefail
: "${CHR:?submit with --export=ALL,CHR=chr21,VCF=...,TAG=...}"
: "${VCF:?set VCF to the query VCF}"
: "${TAG:?set TAG to a short label for this run}"
S=/scratch/$USER/varval
D=$S/data; W=$S/results/score_$TAG; mkdir -p $W
FA=$S/refs/GCA_000001405.15_GRCh38_no_alt_analysis_set.fna
KEY=$D/HG002_GRCh38_1_22_v4.2.1_benchmark.vcf.gz
BED=$D/HG002_GRCh38_1_22_v4.2.1_benchmark_noinconsistent.bed
SIF=$S/containers/hap.py_v0.3.12.sif
echo "== scoring $VCF on $CHR as '$TAG'"
apptainer exec --bind /scratch/$USER $SIF /opt/hap.py/bin/hap.py \
  $KEY $VCF -f $BED -r $FA -o $W/$TAG --engine=vcfeval -l $CHR --threads 4
echo "== summary"
awk -F, 'NR==1||$2=="PASS"||$2=="ALL"{print $1,$2,$3,$4,$5,$7,$11,$12,$14}' $W/$TAG.summary.csv | column -t
echo "== finished"

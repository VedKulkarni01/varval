#!/usr/bin/env bash
#SBATCH --job-name=nf_chr20
#SBATCH --partition=short
#SBATCH --cpus-per-task=4
#SBATCH --mem=16G
#SBATCH --time=08:00:00
#SBATCH --output=/scratch/%u/varval/logs/nf_chr20_%j.log
set -euo pipefail
S=/scratch/$USER/varval
cd $HOME/varval-pipeline
nextflow run . -profile slurm,singularity \
  --input tests/data/samplesheet_chr20.csv \
  --score_region chr20 \
  --bwa_index /scratch/kulkarni.vedan/varval/refs/bwa \
  --strat_tsv /scratch/$USER/varval/refs/GRCh38@all/varval-strata.tsv \
  --strat_dir /scratch/$USER/varval/refs/GRCh38@all \
  --fasta $S/refs/GCA_000001405.15_GRCh38_no_alt_analysis_set.fna \
  --truth_vcf $S/data/HG002_GRCh38_1_22_v4.2.1_benchmark.vcf.gz \
  --truth_bed $S/data/HG002_GRCh38_1_22_v4.2.1_benchmark_noinconsistent.bed \
  --outdir $S/results/nf_chr20 \
  -work-dir $S/work/nf_chr20 \
  -resume
echo "== finished"

#!/usr/bin/env bash
#SBATCH --job-name=nf_chr21
#SBATCH --partition=short
#SBATCH --cpus-per-task=4
#SBATCH --mem=16G
#SBATCH --time=08:00:00
#SBATCH --output=/scratch/%u/varval/logs/nf_chr21_%j.log
set -euo pipefail
S=/scratch/$USER/varval
cd $HOME/varval-pipeline
nextflow run . -profile slurm,singularity \
  --input tests/data/samplesheet_chr21.csv \
  --score_region chr21 \
  --bwa_index /scratch/kulkarni.vedan/varval/refs/bwa \
  --fasta $S/refs/GCA_000001405.15_GRCh38_no_alt_analysis_set.fna \
  --truth_vcf $S/data/HG002_GRCh38_1_22_v4.2.1_benchmark.vcf.gz \
  --truth_bed $S/data/HG002_GRCh38_1_22_v4.2.1_benchmark_noinconsistent.bed \
  --outdir $S/results/nf_chr21 \
  -work-dir $S/work/nf_chr21 \
  -resume
echo "== finished"

#!/usr/bin/env bash
#SBATCH --job-name=call_variants
#SBATCH --partition=short
#SBATCH --cpus-per-task=8
#SBATCH --mem=32G
#SBATCH --time=04:00:00
#SBATCH --output=/scratch/%u/varval/logs/call_%x_%j.log
set -euo pipefail
: "${CHR:?submit with --export=ALL,CHR=chr21}"
for t in gatk samtools bcftools; do command -v $t >/dev/null || { echo "$t not found: activate the varval env first"; exit 1; }; done
S=/scratch/$USER/varval
FA=$S/refs/GCA_000001405.15_GRCh38_no_alt_analysis_set.fna
BAM=$S/results/align_$CHR/$CHR.markdup.bam
OUT=$S/results/calls_$CHR
mkdir -p $OUT $S/data/tmp
cd $OUT

[ -f ${FA%.fna}.dict ] || gatk CreateSequenceDictionary -R $FA
echo "== calling $CHR"
time gatk --java-options "-Xmx16g" HaplotypeCaller -R $FA -I $BAM -L $CHR \
  --native-pair-hmm-threads 8 --tmp-dir $S/data/tmp -O $CHR.raw.vcf.gz
echo "== summary"
bcftools stats $CHR.raw.vcf.gz | grep -E '^SN|^TSTV'
echo "== finished"

#!/usr/bin/env bash
#SBATCH --job-name=align_full
#SBATCH --partition=short
#SBATCH --cpus-per-task=8
#SBATCH --mem=32G
#SBATCH --time=02:00:00
#SBATCH --output=/scratch/%u/varval/logs/align_full_%x_%j.log
set -euo pipefail
: "${CHR:?submit with --export=ALL,CHR=chr21}"
for t in bwa samtools gatk; do command -v $t >/dev/null || { echo "$t not found: activate the varval env first"; exit 1; }; done
S=/scratch/$USER/varval
FA=$S/refs/GCA_000001405.15_GRCh38_no_alt_analysis_set.fna
OUT=$S/results/align_$CHR
mkdir -p $OUT $S/data/tmp
cd $OUT
echo "== versions"; { bwa 2>&1 | grep Version; samtools --version | head -1; gatk --version 2>/dev/null | head -1; } || true

echo "== align and sort $CHR"
time bwa mem -t 8 -R "@RG\tID:HG002.$CHR\tSM:HG002\tLB:lib1\tPL:ILLUMINA\tPU:$CHR" \
  $FA $S/data/fastq/HG002.$CHR.R1.fastq.gz $S/data/fastq/HG002.$CHR.R2.fastq.gz \
  | samtools sort -@ 4 -m 2G -T $S/data/tmp/$CHR.sort -o $CHR.sorted.bam -
samtools index $CHR.sorted.bam

echo "== mark duplicates"
time gatk --java-options "-Xmx8g" MarkDuplicates -I $CHR.sorted.bam -O $CHR.markdup.bam \
  -M $CHR.markdup.metrics.txt --TMP_DIR $S/data/tmp --CREATE_INDEX true

echo "== flagstat after marking"
samtools flagstat -@ 4 $CHR.markdup.bam
echo "== duplicate metrics"
grep -A1 '^LIBRARY' $CHR.markdup.metrics.txt | cut -f1,3,9,10
ls -lh $OUT
echo "== finished"

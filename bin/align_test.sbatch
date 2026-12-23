#!/usr/bin/env bash
#SBATCH --job-name=align_test
#SBATCH --partition=short
#SBATCH --cpus-per-task=4
#SBATCH --mem=16G
#SBATCH --time=00:30:00
#SBATCH --output=/scratch/%u/varval/logs/align_test_%j.log
set -euo pipefail
command -v bwa >/dev/null && command -v samtools >/dev/null || { echo "submit from a shell with the varval env active"; exit 1; }
S=/scratch/$USER/varval
FA=$S/refs/GCA_000001405.15_GRCh38_no_alt_analysis_set.fna
[ -f $FA.bwt ] || { echo "index not built yet: $FA.bwt is missing"; exit 1; }
OUT=$S/results/align_test
cd $OUT

echo "== aligning 200,000 read pairs"
time bwa mem -t 4 -R '@RG\tID:HG002.test\tSM:HG002\tLB:lib1\tPL:ILLUMINA\tPU:test' \
  $FA $S/data/fastq/test200k.chr21.R1.fastq.gz $S/data/fastq/test200k.chr21.R2.fastq.gz \
  | samtools sort -@ 2 -T $OUT/sorttmp -o test200k.sorted.bam -
samtools index test200k.sorted.bam

echo "== read group in the header"
samtools view -H test200k.sorted.bam | grep '^@RG'
echo "== flagstat"
samtools flagstat test200k.sorted.bam
echo "== where the reads landed (reads per chromosome, top 5)"
samtools idxstats test200k.sorted.bam | sort -k3,3nr | head -5
echo "== finished"

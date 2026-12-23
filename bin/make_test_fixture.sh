#!/usr/bin/env bash
# Build tiny test data for nf-test: a 50 kb mini reference and the reads mapping to it.
set -euo pipefail
S=/scratch/$USER/varval
REGION=chr21:10000000-10050000
FA=$S/refs/GCA_000001405.15_GRCh38_no_alt_analysis_set.fna
BAM=$S/results/align_chr21/chr21.markdup.bam
DEST=$HOME/varval-pipeline/tests/data
W=$S/results/fixture
mkdir -p $W $DEST; cd $W

samtools faidx $FA $REGION | sed '1s/.*/>testchr/' > testchr.fa
samtools faidx testchr.fa

samtools view -b -o region.bam $BAM $REGION
samtools collate -O -u region.bam $W/coll.tmp \
  | samtools fastq -n -F 0x900 -s /dev/null -0 /dev/null \
      -1 test_R1.fastq.gz -2 test_R2.fastq.gz -

echo "pairs: $(( $(zcat test_R1.fastq.gz | wc -l) / 4 ))"
cp testchr.fa testchr.fa.fai test_R1.fastq.gz test_R2.fastq.gz $DEST/
ls -lh $DEST

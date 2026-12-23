#!/usr/bin/env bash
# Integrity and chromosome-name checks for the varval input files.
set -uo pipefail
D=/scratch/$USER/varval/data
R=/scratch/$USER/varval/refs
FA=$R/GCA_000001405.15_GRCh38_no_alt_analysis_set.fna
BAM=$D/HG002.novaseq.pcr-free.35x.dedup.grch38_no_alt.chr20.bam

if [ ! -f "$FA" ]; then gunzip -k "$FA.gz"; fi
cp -n "$FA.fai" "$FA.fai.ncbi"
samtools faidx "$FA"
cmp "$FA.fai" "$FA.fai.ncbi" && echo "OK: reference index matches NCBI's"

echo "--- reference contig names"; head -3 "$FA.fai" | cut -f1,2
echo "--- BAM contig names";       samtools view -H "$BAM" | grep '^@SQ' | head -3
echo "--- answer key contig names"; bcftools view -h $D/HG002_GRCh38_1_22_v4.2.1_benchmark.vcf.gz | grep '^##contig' | head -3
echo "--- answer key regions (BED)"; head -2 $D/HG002_GRCh38_1_22_v4.2.1_benchmark_noinconsistent.bed

samtools quickcheck -v "$BAM" && echo "OK: BAM is complete"
echo "--- flagstat"; samtools flagstat -@ 8 "$BAM"

#!/usr/bin/env bash
# Download the input files for varval (HG002, GRCh38). Safe to rerun: curl resumes.
set -euo pipefail
ROOT=/scratch/$USER/varval
B=https://storage.googleapis.com/deepvariant/case-study-testdata
G=https://ftp-trace.ncbi.nlm.nih.gov/ReferenceSamples/giab/release/AshkenazimTrio/HG002_NA24385_son/NISTv4.2.1/GRCh38
R=https://ftp.ncbi.nlm.nih.gov/genomes/all/GCA/000/001/405/GCA_000001405.15_GRCh38/seqs_for_alignment_pipelines.ucsc_ids
BAM=HG002.novaseq.pcr-free.35x.dedup.grch38_no_alt

cd "$ROOT/data"
for f in $BAM.chr20.bam $BAM.chr20.bam.bai; do curl -fL -C - -O "$B/$f"; done
for f in HG002_GRCh38_1_22_v4.2.1_benchmark.vcf.gz HG002_GRCh38_1_22_v4.2.1_benchmark.vcf.gz.tbi HG002_GRCh38_1_22_v4.2.1_benchmark_noinconsistent.bed; do curl -fL -C - -O "$G/$f"; done

cd "$ROOT/refs"
for f in GCA_000001405.15_GRCh38_no_alt_analysis_set.fna.gz GCA_000001405.15_GRCh38_no_alt_analysis_set.fna.fai; do curl -fL -C - -O "$R/$f"; done

echo "Done. Sizes:"
ls -lh "$ROOT/data" "$ROOT/refs"

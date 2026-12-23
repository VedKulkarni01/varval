#!/usr/bin/env bash
# Writes data/MANIFEST.tsv: every input file, where it came from, and its checksum.
set -euo pipefail
S=/scratch/$USER/varval
OUT=$HOME/varval-pipeline/data/MANIFEST.tsv
B=https://storage.googleapis.com/deepvariant/case-study-testdata
G=https://ftp-trace.ncbi.nlm.nih.gov/ReferenceSamples/giab/release/AshkenazimTrio/HG002_NA24385_son/NISTv4.2.1/GRCh38
R=https://ftp.ncbi.nlm.nih.gov/genomes/all/GCA/000/001/405/GCA_000001405.15_GRCh38/seqs_for_alignment_pipelines.ucsc_ids
BAM=HG002.novaseq.pcr-free.35x.dedup.grch38_no_alt
K=HG002_GRCh38_1_22_v4.2.1_benchmark
FA=GCA_000001405.15_GRCh38_no_alt_analysis_set.fna
mkdir -p "$(dirname "$OUT")"
printf 'file\trole\tsource\tdate\tbytes\tsha256\n' > "$OUT"
add() {
  printf '%s\t%s\t%s\t%s\t%s\t%s\n' "$(basename "$1")" "$2" "$3" "$(date -r "$1" +%F)" "$(stat -c %s "$1")" "$(sha256sum "$1" | cut -d' ' -f1)" >> "$OUT"
}
add $S/data/$BAM.chr20.bam "reads chr20, aligned, duplicates flagged" "$B/$BAM.chr20.bam"
add $S/data/$BAM.chr21.bam "reads chr21, aligned, duplicates flagged" "region chr21 of $B/$BAM.bam, cut with samtools view"
add $S/data/$K.vcf.gz "answer key v4.2.1, variants" "$G/$K.vcf.gz"
add $S/data/$K.vcf.gz.tbi "answer key v4.2.1, index" "$G/$K.vcf.gz.tbi"
add $S/data/${K}_noinconsistent.bed "answer key v4.2.1, trusted regions" "$G/${K}_noinconsistent.bed"
add $S/refs/$FA.gz "reference GRCh38 no-alt analysis set" "$R/$FA.gz"
add $S/refs/$FA.fai "reference index" "$R/$FA.fai"
for c in chr20 chr21; do for r in R1 R2; do
  add $S/data/fastq/HG002.$c.$r.fastq.gz "pipeline input reads $c $r" "derived from $BAM.$c.bam by bin/prepare_reads.sbatch"
done; done
column -t -s$'\t' "$OUT" | cut -c1-160

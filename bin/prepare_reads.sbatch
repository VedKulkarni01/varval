#!/usr/bin/env bash
#SBATCH --job-name=prepare_reads
#SBATCH --partition=short
#SBATCH --cpus-per-task=8
#SBATCH --mem=32G
#SBATCH --time=04:00:00
#SBATCH --output=/scratch/%u/varval/logs/prepare_reads_%j.log
set -euo pipefail
command -v samtools >/dev/null || { echo "samtools not found: submit from a shell with the varval env active"; exit 1; }
D=/scratch/$USER/varval/data
B=https://storage.googleapis.com/deepvariant/case-study-testdata
BAM=HG002.novaseq.pcr-free.35x.dedup.grch38_no_alt
mkdir -p "$D/fastq" "$D/tmp"
cd "$D"

if [ ! -s $BAM.chr21.bam.bai ]; then
  echo "== extracting chr21 from the whole-genome BAM"
  samtools view -@ 4 -b -o $BAM.chr21.bam "$B/$BAM.bam" chr21
  samtools index $BAM.chr21.bam
fi

for c in chr20 chr21; do
  echo "== $c: BAM to FASTQ"
  samtools collate -@ 4 -O -u $BAM.$c.bam "$D/tmp/$c" \
    | samtools fastq -@ 4 -n -F 0x900 -0 /dev/null -s "fastq/$c.singletons.fq.gz" \
        -1 "fastq/HG002.$c.R1.fastq.gz" -2 "fastq/HG002.$c.R2.fastq.gz" -
done

echo "== read counts"
for c in chr20 chr21; do for r in R1 R2; do
  echo "$c $r: $(( $(zcat fastq/HG002.$c.$r.fastq.gz | wc -l) / 4 ))"
done; done
ls -lh fastq "$BAM.chr21.bam"
rm -rf "$D/tmp"
echo "== finished"

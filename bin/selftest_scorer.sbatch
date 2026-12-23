#!/usr/bin/env bash
#SBATCH --job-name=selftest
#SBATCH --partition=short
#SBATCH --cpus-per-task=4
#SBATCH --mem=16G
#SBATCH --time=01:00:00
#SBATCH --output=/scratch/%u/varval/logs/selftest_%j.log
set -euo pipefail
for t in bcftools tabix bgzip apptainer; do command -v $t >/dev/null || { echo "$t not found: activate the varval env"; exit 1; }; done
S=/scratch/$USER/varval
D=$S/data; W=$S/results/selftest; mkdir -p $W
FA=$S/refs/GCA_000001405.15_GRCh38_no_alt_analysis_set.fna
KEY=$D/HG002_GRCh38_1_22_v4.2.1_benchmark.vcf.gz
BED=$D/HG002_GRCh38_1_22_v4.2.1_benchmark_noinconsistent.bed
SIF=$S/containers/hap.py_v0.3.12.sif
HAPPY="apptainer exec --bind /scratch/$USER $SIF /opt/hap.py/bin/hap.py"

bcftools view -r chr21 $KEY -Oz -o $W/key.chr21.vcf.gz; tabix -p vcf $W/key.chr21.vcf.gz
bcftools view $W/key.chr21.vcf.gz | awk 'BEGIN{srand(42)} /^#/{print;next} rand()>0.10' | bgzip -c > $W/key.minus10.vcf.gz
tabix -p vcf $W/key.minus10.vcf.gz
echo "records: key $(bcftools view -H $W/key.chr21.vcf.gz | wc -l), minus10 $(bcftools view -H $W/key.minus10.vcf.gz | wc -l)"

run() {
  $HAPPY $2 $3 -f $BED -r $FA -o $W/$1 --engine=vcfeval -l chr21 --threads 4 > $W/$1.log 2>&1 || { echo "FAILED: $1, see $W/$1.log"; return 1; }
  echo "== $1"
  awk -F, 'NR==1||$2=="ALL"{print $1,$2,$3,$4,$5,$7,$11,$12}' $W/$1.summary.csv | column -t
}
run A_key_vs_key        $W/key.chr21.vcf.gz   $W/key.chr21.vcf.gz
run B_missing_10pct     $W/key.chr21.vcf.gz   $W/key.minus10.vcf.gz
run C_extra_10pct       $W/key.minus10.vcf.gz $W/key.chr21.vcf.gz
echo "== expected: A recall 1 precision 1 | B recall ~0.90 precision ~1 | C recall ~1 precision ~0.90"
echo "== finished"

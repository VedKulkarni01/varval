#!/usr/bin/env bash
#SBATCH --job-name=filter
#SBATCH --partition=short
#SBATCH --cpus-per-task=4
#SBATCH --mem=16G
#SBATCH --time=01:00:00
#SBATCH --output=/scratch/%u/varval/logs/filter_%j.log
set -euo pipefail
: "${CHR:?submit with --export=ALL,CHR=chr21}"
for t in gatk bcftools tabix; do command -v $t >/dev/null || { echo "$t not found: activate the varval env"; exit 1; }; done

# --- thresholds: the only lines to change while tuning -------------------
SNP_FILTER='QD < 2.0 || FS > 60.0 || MQ < 30.0 || MQRankSum < -12.5 || ReadPosRankSum < -8.0 || SOR > 4.0'
IND_FILTER='QD < 2.0 || FS > 200.0 || ReadPosRankSum < -20.0 || SOR > 10.0'
# -------------------------------------------------------------------------

S=/scratch/$USER/varval
FA=$S/refs/GCA_000001405.15_GRCh38_no_alt_analysis_set.fna
RAW=$S/results/calls_$CHR/$CHR.raw.vcf.gz
OUT=$S/results/filtered_$CHR; mkdir -p $OUT; cd $OUT
echo "== thresholds"; echo "SNP: $SNP_FILTER"; echo "INDEL: $IND_FILTER"

gatk SelectVariants -V $RAW -select-type SNP -O $OUT/snps.raw.vcf.gz
gatk SelectVariants -V $RAW -select-type INDEL -select-type MIXED -O $OUT/indels.raw.vcf.gz
gatk VariantFiltration -V $OUT/snps.raw.vcf.gz   --filter-expression "$SNP_FILTER" --filter-name snp_hard  -O $OUT/snps.filt.vcf.gz
gatk VariantFiltration -V $OUT/indels.raw.vcf.gz --filter-expression "$IND_FILTER" --filter-name ind_hard -O $OUT/indels.filt.vcf.gz
gatk MergeVcfs -I $OUT/snps.filt.vcf.gz -I $OUT/indels.filt.vcf.gz -O $OUT/$CHR.filtered.vcf.gz

bcftools norm -m -any -f $FA -Oz -o $OUT/$CHR.norm.vcf.gz $OUT/$CHR.filtered.vcf.gz
tabix -f -p vcf $OUT/$CHR.norm.vcf.gz
bcftools norm -m -any -f $FA -Oz -o $OUT/check.vcf.gz $OUT/$CHR.norm.vcf.gz 2>/dev/null
if [ "$(bcftools view -H $OUT/$CHR.norm.vcf.gz | md5sum)" = "$(bcftools view -H $OUT/check.vcf.gz | md5sum)" ]; then echo "OK: normalization is stable"; else echo "WARNING: second normalization changed the file"; fi
rm -f $OUT/check.vcf.gz

echo "== counts before and after"
printf 'raw      %s\n' "$(bcftools view -H $RAW | wc -l)"
printf 'kept     %s\n' "$(bcftools view -H -f PASS $OUT/$CHR.norm.vcf.gz | wc -l)"
printf 'filtered %s\n' "$(bcftools view -H -i 'FILTER!="PASS"' $OUT/$CHR.norm.vcf.gz | wc -l)"
echo "== why variants were filtered"
bcftools query -f '%FILTER\n' $OUT/$CHR.norm.vcf.gz | sort | uniq -c | sort -rn
echo "== ts/tv of kept SNPs (truth set is 2.148)"
bcftools view -f PASS -v snps $OUT/$CHR.norm.vcf.gz | bcftools stats | grep ^TSTV
echo "== finished"

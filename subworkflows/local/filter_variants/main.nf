//
// Mark low-confidence calls, then write every variant in one standard form.
// SNPs and indels are filtered separately because they need different thresholds.
//
include { GATK4_SELECTVARIANTS as SELECT_SNPS   } from '../../../modules/nf-core/gatk4/selectvariants/main'
include { GATK4_SELECTVARIANTS as SELECT_INDELS } from '../../../modules/nf-core/gatk4/selectvariants/main'
include { GATK4_VARIANTFILTRATION as FILTER_SNPS   } from '../../../modules/nf-core/gatk4/variantfiltration/main'
include { GATK4_VARIANTFILTRATION as FILTER_INDELS } from '../../../modules/nf-core/gatk4/variantfiltration/main'
include { GATK4_MERGEVCFS } from '../../../modules/nf-core/gatk4/mergevcfs/main'
include { BCFTOOLS_NORM   } from '../../../modules/nf-core/bcftools/norm/main'

workflow FILTER_VARIANTS {
    take:
    ch_vcf    // channel: [ val(meta), path(vcf), path(tbi) ]
    ch_fasta  // channel: [ val(meta2), path(fasta) ]
    ch_fai    // channel: [ val(meta3), path(fai) ]
    ch_dict   // channel: [ val(meta4), path(dict) ]

    main:
    // SelectVariants wants vcf, index and intervals together, and fasta+fai+dict together
    ch_select_in = ch_vcf.map { meta, vcf, tbi -> [ meta, vcf, tbi, [] ] }
    ch_ref_bundle = ch_fasta.join(ch_fai).join(ch_dict)
                        .map { m, fasta, fai, dict -> [ m, fasta, fai, dict ] }

    SELECT_SNPS(ch_select_in, ch_ref_bundle)
    SELECT_INDELS(ch_select_in, ch_ref_bundle)

    ch_gzi = Channel.value([[:], []])   // no bgzip index needed
    FILTER_SNPS(SELECT_SNPS.out.vcf.join(SELECT_SNPS.out.tbi), ch_fasta, ch_fai, ch_dict, ch_gzi)
    FILTER_INDELS(SELECT_INDELS.out.vcf.join(SELECT_INDELS.out.tbi), ch_fasta, ch_fai, ch_dict, ch_gzi)

    // Collect both filtered files under one meta so MergeVcfs sees a pair
    ch_merge_in = FILTER_SNPS.out.vcf.mix(FILTER_INDELS.out.vcf)
                      .groupTuple()
                      .map { meta, vcfs -> [ meta, vcfs.flatten() ] }
    GATK4_MERGEVCFS(ch_merge_in, ch_dict)

    BCFTOOLS_NORM(GATK4_MERGEVCFS.out.vcf.join(GATK4_MERGEVCFS.out.tbi), ch_fasta)

    emit:
    vcf = BCFTOOLS_NORM.out.vcf
}

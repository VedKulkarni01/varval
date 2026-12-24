//
// Find where this sample differs from the reference.
//
include { GATK4_CREATESEQUENCEDICTIONARY } from '../../../modules/nf-core/gatk4/createsequencedictionary/main'
include { GATK4_HAPLOTYPECALLER          } from '../../../modules/nf-core/gatk4/haplotypecaller/main'

workflow CALL_VARIANTS {
    take:
    ch_bam    // channel: [ val(meta), path(bam) ]
    ch_bai    // channel: [ val(meta), path(bai) ]
    ch_fasta  // channel: [ val(meta2), path(fasta) ]
    ch_fai    // channel: [ val(meta3), path(fai) ]

    main:
    GATK4_CREATESEQUENCEDICTIONARY(ch_fasta)

    // HaplotypeCaller wants bam, its index, intervals and a dragstr model in one tuple.
    // We use no intervals and no dragstr model, so both are empty lists.
    ch_input = ch_bam.join(ch_bai).map { meta, bam, bai -> [ meta, bam, bai, [], [] ] }

    GATK4_HAPLOTYPECALLER(
        ch_input,
        ch_fasta,
        ch_fai,
        GATK4_CREATESEQUENCEDICTIONARY.out.dict,
        [[:], []],   // no dbsnp
        [[:], []]    // no dbsnp index
    )

    emit:
    vcf = GATK4_HAPLOTYPECALLER.out.vcf
    tbi = GATK4_HAPLOTYPECALLER.out.tbi
}

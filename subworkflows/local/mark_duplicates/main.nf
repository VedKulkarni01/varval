//
// Flag duplicate reads so one DNA fragment is not counted as several.
//
include { GATK4_MARKDUPLICATES } from '../../../modules/nf-core/gatk4/markduplicates/main'

workflow MARK_DUPLICATES {
    take:
    ch_bam        // channel: [ val(meta), path(bam) ]
    ch_fasta      // channel: path(fasta)
    ch_fasta_fai  // channel: path(fasta.fai)

    main:
    GATK4_MARKDUPLICATES(ch_bam, ch_fasta, ch_fasta_fai)

    emit:
    bam     = GATK4_MARKDUPLICATES.out.bam
    bai     = GATK4_MARKDUPLICATES.out.bai
    metrics = GATK4_MARKDUPLICATES.out.metrics
}

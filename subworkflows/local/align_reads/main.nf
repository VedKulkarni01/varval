//
// Align paired reads to a reference: build the index, then map and sort.
//
include { BWA_INDEX } from '../../../modules/nf-core/bwa/index/main'
include { BWA_MEM   } from '../../../modules/nf-core/bwa/mem/main'

workflow ALIGN_READS {
    take:
    ch_reads  // channel: [ val(meta), [ reads ] ]
    ch_fasta  // channel: [ val(meta2), path(fasta) ]

    main:
    BWA_INDEX(ch_fasta, "bwa")
    BWA_MEM(ch_reads, BWA_INDEX.out.index, ch_fasta, true)

    emit:
    bam = BWA_MEM.out.bam
}

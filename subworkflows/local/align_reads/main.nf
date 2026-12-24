//
// Align paired reads to a reference. Builds the index only if one isn't supplied.
//
include { BWA_INDEX } from '../../../modules/nf-core/bwa/index/main'
include { BWA_MEM   } from '../../../modules/nf-core/bwa/mem/main'

workflow ALIGN_READS {
    take:
    ch_reads  // channel: [ val(meta), [ reads ] ]
    ch_fasta  // channel: [ val(meta2), path(fasta) ]
    ch_index  // channel: [ val(meta2), path(index_dir) ] or empty to build one

    main:
    ch_index_built = BWA_INDEX(ch_fasta.filter { params.bwa_index == null }, "bwa").index
    ch_use = params.bwa_index ? ch_index : ch_index_built

    BWA_MEM(ch_reads, ch_use, ch_fasta, true)

    emit:
    bam = BWA_MEM.out.bam
}

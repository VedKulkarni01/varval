//
// Score called variants against a truth set, inside its trusted regions.
//
include { HAPPY_LOCAL } from '../../../modules/local/happy/main'

workflow SCORE_CALLS {
    take:
    ch_query  // channel: [ val(meta), path(vcf) ]
    ch_truth  // channel: [ path(truth_vcf), path(regions_bed) ]
    ch_fasta  // channel: [ val(meta2), path(fasta) ]
    ch_fai    // channel: [ val(meta3), path(fai) ]
    ch_strat  // channel: [ val(meta4), path(tsv), path(dir) ]

    main:
    ch_in = ch_query.combine(ch_truth)
                .map { meta, vcf, truth, bed -> [ meta, vcf, truth, bed ] }
    HAPPY_LOCAL(ch_in, ch_fasta, ch_fai, ch_strat)

    emit:
    summary  = HAPPY_LOCAL.out.summary_csv
    extended = HAPPY_LOCAL.out.extended_csv
}

/*
~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~
    IMPORT MODULES / SUBWORKFLOWS / FUNCTIONS
~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~
*/
include { FASTQC                 } from '../modules/nf-core/fastqc/main'
include { ALIGN_READS            } from '../subworkflows/local/align_reads/main'
include { MARK_DUPLICATES        } from '../subworkflows/local/mark_duplicates/main'
include { CALL_VARIANTS          } from '../subworkflows/local/call_variants/main'
include { FILTER_VARIANTS        } from '../subworkflows/local/filter_variants/main'
include { SCORE_CALLS            } from '../subworkflows/local/score_calls/main'
include { SAMTOOLS_FAIDX         } from '../modules/nf-core/samtools/faidx/main'
include { GATK4_CREATESEQUENCEDICTIONARY } from '../modules/nf-core/gatk4/createsequencedictionary/main'
include { MULTIQC                } from '../modules/nf-core/multiqc/main'
include { paramsSummaryMap       } from 'plugin/nf-schema'
include { paramsSummaryMultiqc   } from '../subworkflows/nf-core/utils_nfcore_pipeline'
include { softwareVersionsToYAML } from '../subworkflows/nf-core/utils_nfcore_pipeline'
include { methodsDescriptionText } from '../subworkflows/local/utils_nfcore_varval_pipeline'

/*
~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~
    RUN MAIN WORKFLOW
~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~
*/

workflow VARVAL {

    take:
    ch_samplesheet // channel: samplesheet read in from --input
    multiqc_config
    multiqc_logo
    multiqc_methods_description
    outdir

    main:

    def ch_versions = channel.empty()
    def ch_multiqc_files = channel.empty()
    //
    // MODULE: Run FastQC
    //
    FASTQC(ch_samplesheet)
    ch_multiqc_files = ch_multiqc_files.mix(FASTQC.out.zip.map{ _meta, file -> file })

    //
    // Reference files and their indexes
    //
    def ch_fasta = channel.value([ [id: 'ref'], file(params.fasta, checkIfExists: true) ])
    SAMTOOLS_FAIDX(ch_fasta.map{ m, f -> [ m, f, [] ] }, false)
    def ch_fai  = SAMTOOLS_FAIDX.out.fai
    GATK4_CREATESEQUENCEDICTIONARY(ch_fasta)
    def ch_dict = GATK4_CREATESEQUENCEDICTIONARY.out.dict

    //
    // Reads to scored variants
    //
    def ch_bwa_index = params.bwa_index
        ? channel.value([ [id: 'ref'], file(params.bwa_index, checkIfExists: true) ])
        : channel.empty()
    ALIGN_READS(ch_samplesheet, ch_fasta, ch_bwa_index)
    MARK_DUPLICATES(ALIGN_READS.out.bam, ch_fasta.map{ _m, f -> f }, ch_fai.map{ _m, f -> f })
    CALL_VARIANTS(MARK_DUPLICATES.out.bam, MARK_DUPLICATES.out.bai, ch_fasta, ch_fai, ch_dict)
    FILTER_VARIANTS(CALL_VARIANTS.out.vcf.join(CALL_VARIANTS.out.tbi), ch_fasta, ch_fai, ch_dict)

    def ch_truth = channel.value([ file(params.truth_vcf, checkIfExists: true),
                                   file(params.truth_bed, checkIfExists: true) ])
    def ch_strat = params.strat_tsv
        ? channel.value([ [id: 'strat'], file(params.strat_tsv, checkIfExists: true), file(params.strat_dir, checkIfExists: true) ])
        : channel.value([ [id: 'strat'], [], [] ])
    SCORE_CALLS(FILTER_VARIANTS.out.vcf.map{ m, v -> [m, v] }, ch_truth, ch_fasta, ch_fai, ch_strat)

    ch_multiqc_files = ch_multiqc_files.mix(MARK_DUPLICATES.out.metrics.map{ _m, f -> f })

    //
    // Collate and save software versions
    //
    def topic_versions = channel.topic("versions")
        .distinct()
        .branch { entry ->
            versions_file: entry instanceof Path
            versions_tuple: true
        }

    def topic_versions_string = topic_versions.versions_tuple
        .map { process, tool, version ->
            [ process[process.lastIndexOf(':')+1..-1], "  ${tool}: ${version}" ]
        }
        .groupTuple(by:0)
        .map { process, tool_versions ->
            tool_versions.unique().sort()
            "${process}:\n${tool_versions.join('\n')}"
        }

    def ch_collated_versions = softwareVersionsToYAML(ch_versions.mix(topic_versions.versions_file))
        .mix(topic_versions_string)
        .collectFile(
            storeDir: "${outdir}/pipeline_info",
            name:  'varval_software_'  + 'mqc_'  + 'versions.yml',
            sort: true,
            newLine: true
        )

    //
    // MODULE: MultiQC
    //
    ch_multiqc_files = ch_multiqc_files.mix(ch_collated_versions)
    def ch_summary_params = paramsSummaryMap(workflow, parameters_schema: "nextflow_schema.json")
    def ch_workflow_summary = channel.value(paramsSummaryMultiqc(ch_summary_params))
    ch_multiqc_files = ch_multiqc_files.mix(ch_workflow_summary.collectFile(name: 'workflow_summary_mqc.yaml'))
    def ch_multiqc_custom_methods_description = multiqc_methods_description
        ? file(multiqc_methods_description, checkIfExists: true)
        : file("${projectDir}/assets/methods_description_template.yml", checkIfExists: true)
    def ch_methods_description = channel.value(methodsDescriptionText(ch_multiqc_custom_methods_description))
    ch_multiqc_files = ch_multiqc_files.mix(ch_methods_description.collectFile(name: 'methods_description_mqc.yaml', sort: true))
    MULTIQC(
        ch_multiqc_files.flatten().collect().map { files ->
            [
                [id: 'varval'],
                files,
                multiqc_config
                    ? file(multiqc_config, checkIfExists: true)
                    : file("${projectDir}/assets/multiqc_config.yml", checkIfExists: true),
                multiqc_logo ? file(multiqc_logo, checkIfExists: true) : [],
                [],
                [],
            ]
        }
    )
    emit:multiqc_report = MULTIQC.out.report.map { _meta, report -> [report] }.toList() // channel: /path/to/multiqc_report.html
    versions       = ch_versions                 // channel: [ path(versions.yml) ]
}

/*
~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~
    THE END
~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~
*/

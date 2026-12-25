// Local hap.py module.
// The nf-core module's container lacks RTG Tools, which --engine=vcfeval needs, and
// in this image hap.py is at /opt/hap.py/bin rather than on PATH. This is the same
// image and version (0.3.12) used for the manual chr21 scoring and by DeepVariant's
// published HG002 benchmarks, so scores stay comparable.
process HAPPY_LOCAL {
    tag "$meta.id"
    label 'process_medium'
    container 'docker.io/jmcdani20/hap.py:v0.3.12'

    input:
    tuple val(meta), path(query_vcf), path(truth_vcf), path(regions_bed)
    tuple val(meta2), path(fasta)
    tuple val(meta3), path(fai)
    tuple val(meta4), path(strat_tsv), path(strat_dir)

    output:
    tuple val(meta), path("*.summary.csv") , emit: summary_csv
    tuple val(meta), path("*.extended.csv"), emit: extended_csv
    tuple val(meta), path("*.vcf.gz")       , emit: vcf, optional: true
    tuple val(meta), path("*.vcf.gz.tbi")   , emit: tbi, optional: true
    path "versions.yml"                    , emit: versions

    when:
    task.ext.when == null || task.ext.when

    script:
    def args   = task.ext.args ?: ''
    def prefix = task.ext.prefix ?: "${meta.id}"
    def strat  = strat_tsv ? "--stratification ${strat_tsv}" : ""
    // hap.py resolves the TSV's BED paths relative to the working directory, so
    // link the stratification subfolders in here rather than changing directory.
    def link   = strat_dir ? "for d in ${strat_dir}/*/; do ln -sf \"\$d\" .; done" : "true"
    """
    $link
    /opt/hap.py/bin/hap.py \\
        $truth_vcf \\
        $query_vcf \\
        -f $regions_bed \\
        -r $fasta \\
        --threads $task.cpus \\
        $strat \\
        $args \\
        -o $prefix

    cat <<-END_VERSIONS > versions.yml
    "${task.process}":
        happy: 0.3.12
    END_VERSIONS
    """
}

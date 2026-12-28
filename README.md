# varval

[![CI](https://github.com/VedKulkarni01/varval/actions/workflows/ci.yml/badge.svg)](https://github.com/VedKulkarni01/varval/actions/workflows/ci.yml)
[![Nextflow](https://img.shields.io/badge/nextflow-%E2%89%A525.10.4-brightgreen)](https://www.nextflow.io/)
[![nf-test](https://img.shields.io/badge/unit_tests-nf--test-337ab7.svg)](https://www.nf-test.com)

A germline short-variant calling pipeline for Illumina short reads, validated
against the Genome in a Bottle benchmark.

**On HG002 chromosome 20, scored against GIAB v4.2.1 inside its high-confidence
regions: SNP recall 99.35%, precision 99.36%; indel recall 99.12%, precision
99.40%.**

Performance is not uniform across the genome. SNP recall is 99.92% in easy
regions but **85.79% in low-mappability regions**, and precision falls to
**81.47% in segmental duplications**. The per-stratum breakdown is in
[`docs/results/`](docs/results/).

> This is a research-use analytical validation. It is not a clinically
> validated test.

## What it does

FASTQ in, annotated and scored VCF out:

| Step | Tool |
| --- | --- |
| Read QC | FastQC |
| Align and sort | BWA-MEM, samtools |
| Mark duplicates | GATK MarkDuplicates |
| Call variants | GATK HaplotypeCaller |
| Filter | GATK VariantFiltration (SNPs and indels separately) |
| Normalize | bcftools norm |
| Score against a truth set | hap.py 0.3.12 with the vcfeval engine |
| Summarize | MultiQC |

## Usage

```bash
nextflow run VedKulkarni01/varval \
  -profile <docker|singularity> \
  --input samplesheet.csv \
  --fasta /path/to/GRCh38.fna \
  --truth_vcf /path/to/benchmark.vcf.gz \
  --truth_bed /path/to/benchmark_regions.bed \
  --outdir results
```

`samplesheet.csv`:

```csv
sample,fastq_1,fastq_2
HG002,/abs/path/R1.fastq.gz,/abs/path/R2.fastq.gz
```

Useful options: `--bwa_index` to reuse a prebuilt index, `--score_region chr20`
to restrict scoring to one chromosome, `--strat_tsv` and `--strat_dir` for a
per-stratum breakdown. Add `-profile slurm` on a SLURM cluster.

## Validation

| | Recall | Precision | F1 |
| --- | --- | --- | --- |
| SNP | 0.9935 | 0.9936 | 0.9935 |
| Indel | 0.9912 | 0.9940 | 0.9926 |

HG002, chromosome 20, 35x Illumina 2×151, GRCh38 no-alt analysis set, GIAB
v4.2.1 `noinconsistent` regions, hap.py PASS rows. 71,333 truth SNPs and 11,256
truth indels.

Filter thresholds were tuned on chromosome 21 only. Acceptance criteria were
committed before the chromosome 20 run (see `git log` for
[`assets/acceptance_criteria.yaml`](assets/acceptance_criteria.yaml)), and the
run met all of them.

- [`docs/tuning-log.md`](docs/tuning-log.md) — four tuning runs with the
  evidence for each threshold choice
- [`docs/change-log.md`](docs/change-log.md) — decisions, tool versions, and the
  bugs the module tests caught
- [`docs/results/`](docs/results/) — summary and per-stratum results, and the
  error-review samples

### Error review

A sample of 20 false positives and 20 false negatives was examined by hand. The
false positives share a signature: heterozygous calls with 14–27% allele
fraction, clustered in a few repeat-rich regions near the centromere. The missed
variants split into four causes: low allele fraction (8/20), no alt-supporting
reads despite adequate depth (6/20), near-zero coverage (3/20), and indel
representation differences (3/20).

## Limitations

- One sample (HG002), two chromosomes (20 and 21)
- Illumina short reads only; GRCh38 only
- Small variants only — no structural variants or copy number
- Recall and precision drop substantially in low-mappability regions and
  segmental duplications
- Coding-region indel counts are too small on these chromosomes to support a
  percentage (11 of 11 on chr20, 7 of 8 on chr21)
- Scoring is restricted to the truth set's high-confidence regions; roughly a
  third of called variants fall outside them and are not assessed

## Reproducibility

Every tool runs in a pinned container. `data/MANIFEST.tsv` records the source,
version and SHA-256 checksum of every input.

The pipeline has been run in three environments: an HPC cluster (SLURM with
Apptainer), GitHub Actions (Docker), and Google Cloud Batch with inputs and
outputs in Cloud Storage.

The chromosome 20 run was repeated on Google Cloud and compared against the
HPC result. The hap.py summary matched to six decimal places, including the
raw true-positive, false-negative and false-positive counts. `bcftools isec`
on the two normalised VCFs found **zero records private to either run** across
136,208 variants.

Different scheduler, different container engine, different hardware, identical
variant calls.

The cloud run cost $0.47 (9.5 CPU-hours on Spot VMs, ~18 GB of storage for a
day) and took 2h 23m against 1h 25m on the cluster, the difference being
per-task VM provisioning.

## Credits

Built with [Nextflow](https://www.nextflow.io/) and modules from
[nf-core](https://nf-co.re/). Benchmark data from the
[Genome in a Bottle Consortium](https://www.nist.gov/programs-projects/genome-bottle).

# varval: Changelog

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/)
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## v1.1.0 - 2026-12-27

### Added

- Google Cloud Batch profile (`-profile gcp`), with inputs and outputs in
  Cloud Storage.
- Agent layer under `agent/`: a metrics reader, a deterministic acceptance
  gate, six read-only tools, a grounding checker with 25 tests, and a
  provider-agnostic model loop. Code decides pass or fail; the model only
  explains and drafts prose.

### Verified

The chromosome 20 run was repeated on Google Cloud Batch and compared against
the HPC result. The hap.py summary matched to six decimal places, and
`bcftools isec` found zero records private to either run across 136,208
variants. Three environments now: SLURM with Apptainer, GitHub Actions with
Docker, and Google Cloud Batch.

## v1.0.1 - 2026-12-26

### Fixed

- CI installed nf-test from `get.nf-test.com`, which began returning HTTP 403.
  Now pinned to a specific GitHub release, which also makes the test environment
  reproducible.
- The pipeline test snapshot pins the manifest version string, so it failed
  after the v1.0.0 version bump. Regenerated.
- Removed an `nf-test` binary committed by accident.

## v1.0.0 - 2026-12-25

First validated release.

### Validation

Scored against the GIAB v4.2.1 benchmark on HG002 chromosome 20, inside the truth
set's high-confidence regions, with acceptance criteria committed before the run:

| Type | Recall | Precision | F1 |
| --- | --- | --- | --- |
| SNP | 0.9935 | 0.9936 | 0.9935 |
| Indel | 0.9912 | 0.9940 | 0.9926 |

All four acceptance criteria met. Full evidence in
[`docs/validation-report.md`](docs/validation-report.md).

### Added

- Germline short-variant pipeline: FastQC, BWA-MEM, MarkDuplicates,
  HaplotypeCaller, VariantFiltration, bcftools norm, hap.py scoring, MultiQC
- Five subworkflows, each with an nf-test
- Pipeline-level test on a 50 kb fixture, asserting perfect scoring against the
  pipeline's own PASS calls
- CI running both test suites under Docker on every push
- Per-stratum scoring via GIAB genome stratifications v3.5
- `--bwa_index`, `--score_region`, `--strat_tsv` and `--strat_dir` parameters
- Local hap.py module using a container that bundles RTG Tools, required by the
  vcfeval engine
- Documentation: validation report, SOP, change log, tuning log, and an input
  manifest with checksums

### Known limitations

One sample, two chromosomes, Illumina short reads, GRCh38, small variants only.
Recall falls to 85.79% in low-mappability regions. See the README and the
validation report's limitations section.

### Dependencies

bwa 0.7.19, samtools 1.25, bcftools 1.25, GATK 4.6.2.0, hap.py 0.3.12,
Nextflow 26.10.9, nf-core/tools template 4.2.2, nf-test 0.9.5.

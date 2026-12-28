# Standard operating procedure: running the varval pipeline

| | |
| --- | --- |
| Version | 1.0 |
| Applies to | varval v1.0.0 |
| Purpose | Produce and score germline short-variant calls from Illumina paired-end reads |
| Status | **Research use. Not a clinically validated procedure.** |

## 1. Scope

Covers installing the pipeline, preparing inputs, running it, interpreting the QC
output, and deciding whether a run is acceptable. Does not cover interpreting
individual variants or reporting results to anyone.

## 2. Requirements

**Software.** Java 17 or later; Nextflow 25.10.4 or later; one container engine
(Docker, or Apptainer/Singularity on a shared cluster, where Docker is usually
unavailable). Nothing else needs installing: every tool runs in a container that
Nextflow fetches.

**Compute.** 8 CPUs and 32 GB of memory are sufficient for a single chromosome.
Whole-genome runs need proportionally more. One chromosome takes roughly 1.5
hours end to end.

**Storage.** About 25 GB: 12 GB for the reference and its indexes, 5 GB for input
reads, and 3 GB of working files per run. Working files can be deleted after a
run completes.

## 3. Inputs

| Input | Parameter | Notes |
| --- | --- | --- |
| Samplesheet | `--input` | CSV; see below |
| Reference FASTA | `--fasta` | GRCh38 no-alt analysis set; must be uncompressed |
| Truth VCF | `--truth_vcf` | Benchmark variants, bgzip-compressed and tabix-indexed |
| Truth regions | `--truth_bed` | High-confidence regions of the truth set |
| Output directory | `--outdir` | Created if absent |

Optional: `--bwa_index` (directory holding a prebuilt BWA index, avoiding a
55-minute rebuild), `--score_region` (restrict scoring to one chromosome),
`--strat_tsv` and `--strat_dir` (per-stratum breakdown).

Samplesheet format. **Paths must be absolute.** Relative paths resolve
differently depending on the working directory and will fail validation.

```csv
sample,fastq_1,fastq_2
HG002,/abs/path/R1.fastq.gz,/abs/path/R2.fastq.gz
```

### Before running: verify the inputs

1. Confirm chromosome naming is consistent across the reference, reads, truth VCF
   and truth BED. All must use the same convention (`chr20` or `20`, not a
   mixture). A mismatch produces no error and zero matches — it is the most
   common silent failure.
   ```bash
   head -3 reference.fna.fai | cut -f1
   bcftools view -h truth.vcf.gz | grep -m3 '^##contig'
   head -2 truth_regions.bed
   ```
2. Confirm the compressed read files are intact: `gzip -t file.fastq.gz`.
3. Confirm R1 and R2 contain the same number of reads.
4. Record each input's SHA-256 checksum in a manifest before the run.

## 4. Procedure

### 4.1 Install

```bash
git clone https://github.com/VedKulkarni01/varval
cd varval
nextflow run . -profile test,docker --outdir test-results
```

The built-in test runs the whole pipeline on a 50 kb fixture in about 3 minutes.
It must complete before proceeding. On a cluster, substitute
`-profile test,singularity`.

### 4.2 Run

```bash
nextflow run . \
  -profile <docker|singularity> \
  --input samplesheet.csv \
  --fasta /path/to/GRCh38.fna \
  --truth_vcf /path/to/benchmark.vcf.gz \
  --truth_bed /path/to/benchmark_regions.bed \
  --score_region chr20 \
  --outdir results \
  -work-dir work
```

On a SLURM cluster, add `slurm` to the profile list and submit the command itself
as a batch job; each pipeline step is then submitted as its own job. Do not run
Nextflow on a login node.

If a run fails partway, rerunning the same command with `-resume` continues from
the last completed step.

### 4.3 Check the output

| File | Contains |
| --- | --- |
| `happy/*.summary.csv` | Recall, precision and F1 for SNPs and indels |
| `happy/*.extended.csv` | The same, broken down by genome context |
| `happy/*.happy.vcf.gz` | Every variant labelled TP, FP or FN |
| `bcftools/*.norm.vcf.gz` | The final variant calls |
| `gatk4/*.markdup.bam.metrics` | Duplicate rate |
| `multiqc/multiqc_report.html` | Combined QC summary |

Read the **PASS** rows of the summary, not the ALL rows. The ALL rows score
variants the filters rejected and will understate precision.

## 5. Acceptance and troubleshooting

Compare results against the criteria in `assets/acceptance_criteria.yaml`. Those
criteria must be fixed before a run, not after seeing its results.

| Check fails | Usual cause | Action |
| --- | --- | --- |
| Mapped reads below 99% | Wrong reference, or poor input | Stop. Verify reference version and input checksums |
| Mean coverage below target | Insufficient data | Do not report accuracy; obtain more reads |
| Duplicate rate unusually high | Library preparation issue | Flag it. Do not adjust filters to compensate |
| Precision below floor | Filters too permissive | Return to the tuning chromosome. Never tune on the reporting chromosome |
| Recall below floor | Filters too strict, or a coverage problem | Check coverage first, then filter counts |
| Any metric far above expectation | Possible input or scoring error | Run the ceiling checklist in the criteria file before accepting the result |
| Zero or near-zero recall | Chromosome naming mismatch | Verify naming across all four input types |
| hap.py reports no calls in the region | `--score_region` does not match the data's naming | Check the contig names in the query VCF |

## 6. Data handling

Only openly consented benchmark data (GIAB) was used in validating this
pipeline, and only such data should be processed with the container images as
configured. Processing identifiable human data would require review of the data
handling arrangements, including where container images are fetched from and
where intermediate files are written.

## 7. Change control

Any change to a tool version, container image, reference, filter threshold or
acceptance criterion requires the full validation to be repeated. Documentation-
only changes do not. Record every change in `docs/change-log.md` with the reason
and which tests were rerun.

## 8. Records

Retain for each run: the samplesheet, the parameters used, the input manifest
with checksums, the scoring summary and extended CSVs, the MultiQC report, and
the git commit of the pipeline version used. Generated reports print the commit,
container versions and the checksum of the acceptance criteria file.

---

Author: Vedant Kulkarni
Approved by: _________________________  Date: ____________

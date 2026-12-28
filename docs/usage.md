# varval: Usage

## Before you start

Run the built-in test. It exercises the whole pipeline on a bundled 50 kb
fixture in about three minutes and must pass before you trust anything else.

```bash
nextflow run VedKulkarni01/varval -profile test,docker --outdir test-results
```

On a cluster without Docker, use `-profile test,singularity`.

## Requirements

- Java 17 or later
- Nextflow 25.10.4 or later
- One container engine: Docker, or Apptainer/Singularity on a shared cluster

Nothing else needs installing. Every tool runs in a pinned container that
Nextflow fetches.

For a single chromosome, 8 CPUs and 32 GB of memory are enough and the run takes
roughly 1.5 hours. Allow about 25 GB of disk: 12 GB for the reference and its
indexes, 5 GB for input reads, and 3 GB of working files per run.

## Samplesheet

A CSV with three columns and a header. **Paths must be absolute** — relative
paths resolve differently depending on the working directory and will fail
validation.

```csv
sample,fastq_1,fastq_2
HG002,/data/reads/HG002.R1.fastq.gz,/data/reads/HG002.R2.fastq.gz
```

| Column | Meaning |
| --- | --- |
| `sample` | Sample identifier; becomes the output file prefix |
| `fastq_1` | Absolute path to the R1 gzipped FASTQ |
| `fastq_2` | Absolute path to the R2 gzipped FASTQ |

Paired-end Illumina reads only. The pipeline does not handle single-end data.

## Parameters

### Required

| Parameter | Description |
| --- | --- |
| `--input` | Samplesheet CSV |
| `--fasta` | Reference FASTA, uncompressed. GRCh38 no-alt analysis set |
| `--truth_vcf` | Benchmark VCF, bgzip-compressed and tabix-indexed |
| `--truth_bed` | High-confidence regions of the truth set |
| `--outdir` | Output directory; created if absent |

### Optional

| Parameter | Description |
| --- | --- |
| `--bwa_index DIR` | Directory holding a prebuilt BWA index. Avoids a ~55-minute rebuild |
| `--score_region chr20` | Restrict scoring to one chromosome |
| `--strat_tsv FILE` | GIAB stratification TSV, for a per-stratum breakdown |
| `--strat_dir DIR` | Directory the stratification TSV's relative paths resolve against |

## Checking your inputs

These four checks take two minutes and prevent the most common silent failures.

**1. Chromosome naming must match across all four inputs.** The reference, the
reads, the truth VCF and the truth BED must all use the same convention
(`chr20` or `20`, not a mixture). A mismatch produces no error and zero matches,
which is the single most common way to get a meaningless result.

```bash
head -3 reference.fna.fai | cut -f1
bcftools view -h truth.vcf.gz | grep -m3 '^##contig'
head -2 truth_regions.bed
```

**2. The compressed reads must be intact.**

```bash
gzip -t reads.R1.fastq.gz && gzip -t reads.R2.fastq.gz
```

**3. R1 and R2 must contain the same number of reads.**

**4. Record a checksum of every input before the run**, so the result can be
tied to exactly what produced it. See `data/MANIFEST.tsv` for the format used
here.

## Running

### Locally or on a single machine

```bash
nextflow run VedKulkarni01/varval \
  -profile docker \
  --input samplesheet.csv \
  --fasta      /refs/GRCh38.fna \
  --truth_vcf  /refs/benchmark.vcf.gz \
  --truth_bed  /refs/benchmark_regions.bed \
  --outdir     results
```

### On a SLURM cluster

Add `slurm` to the profile list and submit the command itself as a batch job.
Each pipeline step is then submitted as its own job.

```bash
nextflow run VedKulkarni01/varval -profile slurm,singularity ...
```

**Do not run Nextflow on a login node.** It starts a Java process that most
shared clusters will kill for memory.

### On Google Cloud Batch

```bash
nextflow run VedKulkarni01/varval \
  -profile gcp,docker \
  --input samplesheet.csv \
  --fasta     gs://your-bucket/refs/GRCh38.fna \
  --truth_vcf gs://your-bucket/truth/benchmark.vcf.gz \
  --truth_bed gs://your-bucket/truth/benchmark_regions.bed \
  --outdir    gs://your-bucket/results \
  -work-dir   gs://your-bucket/work
```

Set `google.project` and `google.location` in `conf/gcp.config` first. The Batch,
Compute Engine and Cloud Storage APIs must be enabled, and the project's default
Compute Engine service account needs `batch.agentReporter`, `storage.objectAdmin`,
`logging.logWriter` and `artifactregistry.reader`. On a new project that account
often has no roles at all, which presents as "no VM has agent reporting
correctly" rather than as a permissions error.

### Resuming

If a run fails partway, rerunning the same command with `-resume` continues from
the last completed step rather than starting over.

## Reproducibility

Specify a pipeline version so a rerun uses the same code:

```bash
nextflow run VedKulkarni01/varval -r 1.1.0 ...
```

The version, the container digests and the parameters used are recorded in
`<outdir>/pipeline_info/`.

# varval

[![CI](https://github.com/VedKulkarni01/varval/actions/workflows/ci.yml/badge.svg)](https://github.com/VedKulkarni01/varval/actions/workflows/ci.yml)
[![Nextflow](https://img.shields.io/badge/nextflow-%E2%89%A525.10.4-brightgreen)](https://www.nextflow.io/)
[![nf-test](https://img.shields.io/badge/unit_tests-nf--test-337ab7.svg)](https://www.nf-test.com)
[![release](https://img.shields.io/badge/release-v1.1.0-blue)](https://github.com/VedKulkarni01/varval/releases)

A germline short-variant calling pipeline for Illumina short reads, **validated
against the Genome in a Bottle benchmark** with acceptance criteria fixed before
the reporting run.

Most pipelines report that they work. This one reports how well, where it fails,
and what that was measured against.

> Research-use analytical validation. **Not a clinically validated test.**

## Headline result

HG002 chromosome 20, scored against GIAB v4.2.1 inside its high-confidence
regions, PASS rows only:

| | Recall | Precision | F1 | Truth variants |
| --- | --- | --- | --- | --- |
| SNP | **99.35%** | **99.36%** | 99.35% | 71,333 |
| Indel | **99.12%** | **99.40%** | 99.26% | 11,256 |

**Performance is not uniform.** SNP recall is 99.92% in easy regions and
**85.79% where read mapping is unreliable**; precision falls to **81.47% in
segmental duplications**. A single headline number would hide a 14-point range.

```mermaid
xychart-beta
    title "SNP recall by genome context (chr20)"
    x-axis ["Easy regions", "Coding (CDS)", "Tandem repeats", "All difficult", "Segmental dups", "Low mappability"]
    y-axis "Recall %" 80 --> 100
    bar [99.92, 99.44, 98.99, 96.18, 94.04, 85.79]
```

## What it does

```mermaid
flowchart LR
    FQ[FASTQ pairs] --> QC[FastQC]
    FQ --> ALN[BWA-MEM<br/>+ samtools sort]
    ALN --> DUP[GATK<br/>MarkDuplicates]
    DUP --> CALL[GATK<br/>HaplotypeCaller]
    CALL --> SPLIT{split by<br/>variant type}
    SPLIT -->|SNPs| FS[VariantFiltration<br/>SNP thresholds]
    SPLIT -->|indels| FI[VariantFiltration<br/>indel thresholds]
    FS --> MERGE[MergeVcfs]
    FI --> MERGE
    MERGE --> NORM[bcftools norm<br/>split + left-align]
    NORM --> SCORE[hap.py<br/>vcfeval engine]
    TRUTH[(GIAB truth set<br/>+ high-conf BED)] --> SCORE
    SCORE --> OUT[Scored metrics<br/>overall + per stratum]
    QC --> MQC[MultiQC]
    DUP --> MQC

    style TRUTH fill:#2d4a63,color:#fff
    style OUT fill:#2d6344,color:#fff
```

SNPs and indels are filtered separately because they need different thresholds.
Scoring happens inside the pipeline, so every run is measured rather than
assumed.

## Quick start

```bash
nextflow run VedKulkarni01/varval \
  -profile test,docker \
  --outdir results
```

That runs the whole pipeline on a bundled 50 kb fixture in about three minutes.
It must pass before you trust anything else.

Then on real data:

```bash
nextflow run VedKulkarni01/varval \
  -profile docker \
  --input samplesheet.csv \
  --fasta      /path/to/GRCh38.fna \
  --truth_vcf  /path/to/benchmark.vcf.gz \
  --truth_bed  /path/to/benchmark_regions.bed \
  --outdir     results
```

`samplesheet.csv` — **paths must be absolute**:

```csv
sample,fastq_1,fastq_2
HG002,/abs/path/R1.fastq.gz,/abs/path/R2.fastq.gz
```

| Option | Effect |
| --- | --- |
| `--bwa_index DIR` | Reuse a prebuilt BWA index (saves ~55 min) |
| `--score_region chr20` | Restrict scoring to one chromosome |
| `--strat_tsv` / `--strat_dir` | Per-stratum breakdown via GIAB stratifications |
| `-profile slurm` | Submit each step as its own SLURM job |
| `-profile gcp` | Run on Google Cloud Batch |

Requirements: Java 17+, Nextflow 25.10.4+, and one container engine. Every tool
runs in a pinned container, so nothing else needs installing.

## Runs the same everywhere

```mermaid
flowchart TB
    subgraph three[Three environments, same inputs]
        direction LR
        HPC["HPC cluster<br/>SLURM + Apptainer"]
        GH["GitHub Actions<br/>Docker"]
        GCP["Google Cloud Batch<br/>Cloud Storage"]
    end
    three --> R["Identical results<br/>0 records private to either run<br/>across 136,208 variants"]
    style R fill:#2d6344,color:#fff
```

The chromosome 20 run was repeated on Google Cloud and compared with the HPC
result. The hap.py summary matched to six decimal places, including raw TP, FN
and FP counts. `bcftools isec` on the two normalised VCFs found **zero records
private to either run** across 136,208 variants.

Different scheduler, different container engine, different hardware, identical
variant calls.

The cloud run cost **$0.47** (9.5 CPU-hours on Spot VMs, ~18 GB storage for a
day) and took 2h 23m against 1h 25m on the cluster, the difference being
per-task VM provisioning.

## How the validation was done

```mermaid
flowchart LR
    T["Tune thresholds<br/><b>chr21 only</b><br/>4 runs, logged"] --> F["Freeze criteria<br/><b>git commit</b><br/>24 Dec 11:10"]
    F --> R["Report<br/><b>chr20, one run</b><br/>never tuned on"]
    R --> C["Compare<br/>against floors"]
    style F fill:#63452d,color:#fff
```

Thresholds were tuned on chromosome 21 and chromosome 20 was never used for
tuning. Acceptance criteria were committed **before** the reporting run, which
`git log` on
[`assets/acceptance_criteria.yaml`](assets/acceptance_criteria.yaml) proves. The
run met all four.

The criteria also set a **ceiling**: any metric more than 0.8 points above the
chr21 result triggers a leakage checklist before the result can be reported. A
result far better than expected is as suspicious as one far worse.

Only one threshold was moved from GATK's defaults: mapping quality, from 40 to
30. It accounted for 7,134 of the 10,055 SNPs removed at defaults, far more than
any other filter. Loosening it recovered 184 true variants at the cost of 148
false positives. The reasoning for each run is in
[`docs/tuning-log.md`](docs/tuning-log.md).

### Error review

Twenty false positives and twenty missed variants were examined by hand.

The false positives share a signature: heterozygous calls at 14–27% allele
fraction, clustered in a few repeat-rich regions near the centromere. A real
heterozygote sits near 50%; these look like reads from elsewhere in the genome
mapping to the wrong place.

The missed variants split into four causes: low allele fraction (8/20), no
alt-supporting reads despite adequate depth (6/20), near-zero coverage (3/20),
and indel representation differences (3/20). Coverage is not the main
limitation.

## The agent

An optional layer that reads a run's output, applies the frozen criteria, and
drafts the results section of the validation report.

```mermaid
flowchart TB
    CSV[hap.py CSVs] --> M["metrics.py<br/><i>parse</i>"]
    M --> G["gate.py<br/><i>PASS or FAIL</i>"]
    M --> T["tools.py<br/><i>6 read-only tools</i>"]
    G --> T
    T <--> L(["agent.py + model<br/><i>explains, drafts prose</i>"])
    L --> D[Draft]
    D --> CK["checker.py<br/><i>is every figure<br/>in the data?</i>"]
    CK --> H{{"Human sign-off"}}

    style G fill:#2d4a63,color:#fff
    style CK fill:#2d4a63,color:#fff
    style L fill:#63452d,color:#fff
    style H fill:#5c2d63,color:#fff
```

**Code decides, the model explains.** The pass-or-fail verdict is computed by
`gate.py` and the model cannot influence it. The model only writes prose, and a
human signs off.

Its value was measured rather than assumed — three arms, same model and task,
five repeats each. Two no-tools runs hit the Groq rate limit, so that arm has
three successful runs:

| Given | Ungrounded figures per draft |
| --- | --- |
| Tools + loop | 0.20 |
| Same parsed data, one prompt, no tools | 0.00 |
| **Raw hap.py CSVs** | **14.20** |

The parsing and filtering layer accounts for essentially all the benefit. The
loop made no measurable difference on this task, which is the expected result
when every figure needed is known in advance and fits in one prompt. Full
reasoning, including what that does *not* establish, is in
[`agent/README.md`](agent/README.md).

```bash
pip install -e agent/
varval-agent --prefix chr20          # exits non-zero if a figure isn't in the data
```

## Limitations

- One sample (HG002), two chromosomes (20 and 21); no replicates
- Illumina short reads only; GRCh38 only; small variants only
- Recall and precision fall substantially in low-mappability regions and
  segmental duplications
- About a third of called variants fall outside the truth set's high-confidence
  regions and are **not assessed at all**
- Coding-region indel performance rests on 11 variants, reported as a fraction
- No orthogonal confirmation: all evidence comes from one benchmark truth set
- Reads were reconstructed from an aligned BAM, so reads whose mate mapped to
  another chromosome are absent

## Documentation

| | |
| --- | --- |
| [`docs/validation-report.md`](docs/validation-report.md) | Full validation evidence, AMP/CAP-guideline structure |
| [`docs/SOP.md`](docs/SOP.md) | How to run it, check it, and what to do when a check fails |
| [`docs/change-log.md`](docs/change-log.md) | Every decision, tool version, and bug the tests caught |
| [`docs/tuning-log.md`](docs/tuning-log.md) | Four tuning runs with the evidence behind each threshold |
| [`docs/results/`](docs/results/) | Raw metrics, per-stratum breakdowns, error samples |
| [`agent/README.md`](agent/README.md) | The agent's design, measurement, and limits |

## Testing

```bash
nf-test test subworkflows/local/   # five subworkflows, one test each
nf-test test tests/default.nf.test # whole pipeline on the fixture
pytest agent/tests/ -q             # 30 tests on the grounding checker
```

CI runs the first two under Docker on every push. The pipeline test asserts that
scoring the fixture against its own PASS calls gives exactly 1.0, so any drift
in variant calling fails immediately.

The module tests caught six bugs before any full run: a missing read group, an
output filename collision, a missing BAM index, a container without the engine
hap.py needs, an upstream module passing query before truth (which would have
swapped recall and precision), and a hard-coded chromosome.

## Credits

Built with [Nextflow](https://www.nextflow.io/) and modules from
[nf-core](https://nf-co.re/). Benchmark data from the
[Genome in a Bottle Consortium](https://www.nist.gov/programs-projects/genome-bottle).
Tool citations in [`CITATIONS.md`](CITATIONS.md).

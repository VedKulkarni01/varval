# varval: Output

All paths are relative to the directory given by `--outdir`.

## Where to look first

| File | What it tells you |
| --- | --- |
| `happy/*.summary.csv` | Recall, precision and F1 for SNPs and indels. **The headline result** |
| `happy/*.extended.csv` | The same, broken down by genome context |
| `happy/*.happy.vcf.gz` | Every variant labelled TP, FP or FN |
| `bcftools/*.norm.vcf.gz` | The final variant calls |
| `multiqc/multiqc_report.html` | Combined QC across every step |

**Read the PASS rows, not the ALL rows.** The ALL rows score variants the
filters rejected and will understate precision. Every figure reported by this
project comes from PASS rows.

## Directory by directory

### `fastqc/`

Per-sample read quality reports. Look at per-base quality, adapter content and
duplication level.

### `bwa/`

`<sample>.bam` — reads aligned to the reference and coordinate-sorted. Also
contains the BWA index if the pipeline built one, which it skips when
`--bwa_index` is given.

### `gatk4/`

| File | Contents |
| --- | --- |
| `<sample>.markdup.bam` | Duplicates flagged, not removed |
| `<sample>.markdup.bam.metrics` | Duplicate rate. Above ~15% suggests a library problem |
| `<sample>.vcf.gz` | Raw HaplotypeCaller output, unfiltered |
| `<reference>.dict` | Sequence dictionary |

### `select/` and `filter/`

SNPs and indels separated, then filtered with their own thresholds. SNPs and
indels need different filters, so they are handled separately and merged
afterwards.

Filtered variants are **flagged, not deleted**: they carry `snp_hard` or
`ind_hard` in the FILTER column. This keeps them available for review.

### `bcftools/`

`<sample>.norm.vcf.gz` — the final calls, with multi-allelic sites split and
indels left-aligned. **This is the file to use downstream.** Normalisation
matters because the same indel can be written several ways, and comparison tools
will treat the variants as different unless both files are normalised the same
way.

### `happy/`

Scoring against the truth set, inside its high-confidence regions.

`*.summary.csv` columns worth knowing:

| Column | Meaning |
| --- | --- |
| `TRUTH.TOTAL` | Truth variants in the scored region |
| `TRUTH.TP` | Correctly called |
| `TRUTH.FN` | Missed |
| `QUERY.FP` | Called but not in the truth set |
| `QUERY.UNK` | Called outside the high-confidence regions, **not scored** |
| `METRIC.Recall` | TP / TRUTH.TOTAL |
| `METRIC.Precision` | TP / (TP + FP) |

`QUERY.UNK` is worth attention. Roughly a third of calls typically fall outside
the truth set's confident regions and are assessed neither way. A validation
covers less of the genome than the headline number suggests.

`*.extended.csv` repeats all of this per genome stratum when `--strat_tsv` is
given. This is where non-uniform performance shows up: on the validation run
here, SNP recall was 99.92% in easy regions and 85.79% in low-mappability
regions.

**Strata with few truth variants should be read as fractions, not percentages.**
A stratum with 8 truth variants reporting "87.5%" means seven of eight, and the
confidence interval is enormous.

### `multiqc/`

`multiqc_report.html` combines FastQC and duplicate metrics into one page.
Useful as a first look before reading any CSV.

### `pipeline_info/`

Execution report, timeline, trace and the software versions used. Retain this:
it is what ties a result to the code and containers that produced it.

## Judging a run

Compare against written acceptance criteria rather than impressions. See
[`assets/acceptance_criteria.yaml`](../assets/acceptance_criteria.yaml) for the
format used here, and [`docs/SOP.md`](SOP.md) for what to do when a check fails.

Criteria should be fixed **before** a run, not after seeing its result.

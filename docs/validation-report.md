# Validation report: varval germline short-variant pipeline

| | |
| --- | --- |
| Pipeline | VedKulkarni01/varval |
| Report date | 2026-12-25 |
| Reporting run | chromosome 20, 2026-12-24 |
| Status | **Research-use analytical validation. Not a clinically validated test.** |

This report records the evidence that the varval pipeline meets the acceptance
criteria fixed before its reporting run. It follows the structure recommended by
the AMP and CAP joint guideline on validating next-generation sequencing
bioinformatics pipelines (Roy et al., J Mol Diagn 2018), adapted for a
single-sample research demonstration.

## 1. Intended use

Detection of germline single-nucleotide variants and small insertions and
deletions from Illumina paired-end short reads aligned to GRCh38, for research
and method-development purposes. The pipeline also scores its own output against
a benchmark truth set, which is what this report assesses.

Out of scope: structural variants, copy-number variants, somatic calling,
non-Illumina data, references other than GRCh38, and any clinical reporting.

## 2. Materials

| Item | Identity |
| --- | --- |
| Sample | HG002 (NIST NA24385), GIAB Ashkenazim son; open consent |
| Reads | Illumina NovaSeq, PCR-free, 2×151, ~35x; from the precisionFDA Truth Challenge V2 dataset, extracted per chromosome from the aligned BAM |
| Reference | GRCh38 no-alt analysis set, GCA_000001405.15 |
| Truth set | GIAB v4.2.1 small-variant benchmark, HG002, `noinconsistent` high-confidence BED |
| Stratifications | GIAB genome stratifications v3.5, GRCh38 |
| Scorer | hap.py 0.3.12 (`docker.io/jmcdani20/hap.py:v0.3.12`), vcfeval engine |

Eleven input files are recorded in [`data/MANIFEST.tsv`](../data/MANIFEST.tsv)
with source URL, download date, byte size and SHA-256 checksum.

Tool versions: bwa 0.7.19-r1273, samtools 1.25, bcftools 1.25, GATK 4.6.2.0
(4.7.0.0 in container-resolved CI runs), Nextflow 26.10.9, nf-test 0.9.5. Every
process runs in a pinned container. See
[`docs/change-log.md`](change-log.md).

GIAB now marks v4.2.1 as deprecated for HG002 in favour of the draft v5.0q.
v4.2.1 was retained as the primary benchmark so that results remain comparable
with published work.

## 3. Methods

FastQC; BWA-MEM alignment with read groups; samtools sort; GATK MarkDuplicates
(duplicates flagged, not removed); GATK HaplotypeCaller restricted to the target
chromosome; GATK VariantFiltration with separate SNP and indel thresholds;
bcftools norm (multi-allelic split, left-alignment); hap.py scoring against the
truth set inside its high-confidence regions, with stratification.

### Threshold derivation

Filter thresholds were tuned on **chromosome 21 only**. Chromosome 20 was
reserved for a single reporting run and was never used for tuning.

Four tuning runs are recorded in [`docs/tuning-log.md`](tuning-log.md). The only
threshold moved from GATK's published defaults was mapping quality, from
`MQ < 40` to `MQ < 30`, chosen because MQ accounted for 7,134 of the 10,055 SNPs
removed at defaults — far more than any other filter. Loosening it recovered 184
true variants at the cost of 148 additional false positives, and gave the best F1
of the four runs. Recall was weighted above precision on the grounds that a
missed variant is a missed finding.

### Pre-run freeze

Acceptance criteria were committed in `b3b727c` on 2026-12-24 at 11:10:02, before
the chromosome 20 run script was committed in `bb599ca`. No tuning commit
postdates the criteria commit. See `git log -- assets/acceptance_criteria.yaml`.

### Pipeline equivalence

Before the reporting run, the Nextflow pipeline was run on chromosome 21 and
reproduced the manually scripted result to six decimal places (SNP recall
0.989902, precision 0.989202; identical TP, FN and FP counts). Raw query record
counts differed by 7 of ~71,000, all outside the high-confidence regions, so
scores were unaffected.

## 4. Results

Chromosome 20, hap.py PASS rows, inside GIAB v4.2.1 high-confidence regions.

| Type | Truth total | TP | FN | FP | Recall | Precision | F1 |
| --- | --- | --- | --- | --- | --- | --- | --- |
| SNP | 71,333 | 70,866 | 467 | 458 | 0.993453 | 0.993581 | 0.993517 |
| Indel | 11,256 | 11,157 | 99 | 67 | 0.991205 | 0.994031 | 0.992616 |

### Acceptance criteria

| Criterion | Floor | Result | Outcome |
| --- | --- | --- | --- |
| SNP recall | ≥ 0.985 | 0.9935 | Pass |
| SNP precision | ≥ 0.985 | 0.9936 | Pass |
| Indel recall | ≥ 0.975 | 0.9912 | Pass |
| Indel precision | ≥ 0.975 | 0.9940 | Pass |

### Ceiling check

The criteria required investigation if any metric exceeded the chromosome 21
value by more than 0.008. The largest difference was +0.0044 (SNP precision), so
the leakage and scoring checklist was not triggered. Two independent indicators
support this: `QUERY.UNK` was 34,775 (non-zero, confirming query and truth are
distinct files), and `TRUTH.TOTAL` of 71,333 SNPs is consistent with published
GIAB chromosome 20 counts.

### Stratification-weighted prediction

Required by the criteria. Applying chromosome 21 per-stratum recall to
chromosome 20's region composition predicts 0.9918 for SNPs and 0.9880 for
indels, against actual values of 0.9935 and 0.9912 — differences of +0.0016 and
+0.0032. Roughly half the SNP improvement is explained by composition
(chromosome 20 is 15.3% difficult regions against chromosome 21's 19.2%); the
remainder is a within-stratum difference. Details in
[`docs/results/stratification_weighted_prediction.md`](results/stratification_weighted_prediction.md).

## 5. Performance by genome context

| Stratum | SNP recall | SNP n | Indel recall | Indel n |
| --- | --- | --- | --- | --- |
| Easy regions | 0.9992 | 60,394 | 0.9979 | 3,388 |
| All difficult regions | 0.9618 | 10,939 | 0.9883 | 7,868 |
| Low mappability | **0.8579** | 2,723 | **0.8608** | 158 |
| Segmental duplications | 0.9404 | 1,510 | 0.9648 | 142 |
| Tandem repeats and homopolymers | 0.9899 | 3,970 | 0.9904 | 7,421 |
| Coding regions (RefSeq CDS) | 0.9944 | 533 | 11 of 11 | 11 |

Precision in segmental duplications is 0.8147 for SNPs, the weakest figure in
the assessment: approximately one in five SNP calls in those regions is
incorrect.

The headline figure of 99.35% SNP recall therefore conceals a 14-point range,
from 99.92% in easy regions to 85.79% where read mapping is unreliable. The same
pattern held on chromosome 21 (79.00% and 80.88% in low-mappability regions and
segmental duplications respectively), so it is a property of the method rather
than of one chromosome.

Coding-region indel counts are too small on these chromosomes to express as a
percentage and are reported as fractions.

## 6. Error analysis

Twenty false positives that passed filtering and twenty missed variants were
examined by hand, with supporting evidence recorded in
[`docs/results/`](results/).

**False positives.** All twenty were heterozygous calls with an allele fraction
between 14% and 27%, against the ~50% expected of a true heterozygote. QD ranged
from 2.03 to 9.79, with several just above the 2.0 filter threshold. They cluster
tightly: seven within a 5 kb window near the chromosome 20 centromere, and
further pairs elsewhere. Random sequencing error does not cluster; the pattern is
consistent with reads from paralogous regions mapping to these positions.

Before filtering there were 777 false positives (699 SNP, 78 indel). Filtering
removed a net 252, leaving 525 in the PASS set (458 SNP, 67 indel).

**Missed variants.** Four distinct causes, from the pileup at each position:

| Cause | Count | Evidence |
| --- | --- | --- |
| Low allele fraction | 8/20 | Depth 17–30, alt reads present at 5–37% |
| No alt-supporting reads | 6/20 | Depth 14–31, zero non-reference bases |
| Near-zero coverage | 3/20 | Depth 1–4 |
| Indel representation | 3/20 | Alt fraction 88–100%; same change written differently |

Coverage is therefore not the principal limitation: it accounts for 3 of 20. The
first group shares the false positives' signature, indicating that the regions
generating spurious low-fraction calls also mask real variants.

Across all scored variants, 101 cases were classified as both false negative and
false positive: a variant was called at a true position but with the wrong allele
or genotype.

### Indicated improvement, not implemented

The false-positive signature suggests that a filter on allele fraction (for
example, rejecting heterozygous calls below 25%) would remove most of them. This
was **not** evaluated, because the thresholds were frozen and chromosome 20 had
been consumed as the reporting set. Any such filter must be tuned and assessed on
a tuning chromosome before adoption, and would require revalidation.

## 7. Deviations

The chromosome 20 FASTQ files were truncated by a cancelled job on 2026-12-24 and
rebuilt from the source BAM. The rebuilt files' SHA-256 checksums match the
values recorded in `data/MANIFEST.tsv` exactly, confirming the conversion is
deterministic and that the inputs are identical to those originally recorded. The
reporting run used the rebuilt files.

A single read group was applied per chromosome, although the source data spans
multiple sequencer lanes. This does not affect variant calling for this sample.

Scoring was restricted to one chromosome per run using a `--score_region`
parameter. An earlier hard-coded value was caught by the module test suite and
replaced.

## 8. Limitations

- One sample, two chromosomes; no replicate samples or runs
- Illumina short reads only; GRCh38 only; small variants only
- Recall and precision fall substantially in low-mappability regions and
  segmental duplications
- Approximately one third of called variants fall outside the truth set's
  high-confidence regions and are therefore unassessed
- Coding-region indel performance rests on 11 variants
- The stratification-weighted prediction uses only the easy/difficult partition,
  because the finer strata overlap and cannot be summed
- No orthogonal confirmation: all evidence derives from one benchmark truth set
- Reads were reconstructed from an aligned BAM rather than obtained as original
  FASTQ; reads whose mate mapped to another chromosome are absent

## 9. Reproducibility

Every input is recorded in `data/MANIFEST.tsv` with a checksum. Every tool runs
in a pinned container. Continuous integration runs the full test suite, with
the pipeline tests under Docker, on every push to `dev` and `master` and on every
pull request; the validation itself was performed under Apptainer on an
HPC cluster. Output file lists, tool versions and the checksum of the scoring
summary matched exactly between the two environments, establishing that the
pipeline produces identical results across container engines and machines.

Binary outputs do not match byte-for-byte between environments, because BAM and
VCF headers embed command lines and file paths. These are excluded from snapshot
checksums and verified by content assertions instead.

## 10. Conclusion

The varval pipeline met all four acceptance criteria on the chromosome 20
reporting run, with SNP recall 99.35% and precision 99.36%, and indel recall
99.12% and precision 99.40%. Performance is strongly dependent on genome context,
falling to 85.79% SNP recall in low-mappability regions. The pipeline is suitable
for research use within the limitations stated above. It has not been validated
for clinical use.

---

Prepared by: Ved Kulkarni
Reviewed and approved by: _________________________  Date: ____________

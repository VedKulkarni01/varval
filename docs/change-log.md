# Change log

Decisions, versions and fixes for the varval pipeline. Any change to a tool
version, container, reference, filter threshold or acceptance criterion
triggers a full revalidation.

## Tool versions (frozen 2026-12-23)

| Tool | Version |
| --- | --- |
| bwa | 0.7.19-r1273 |
| samtools | 1.25 |
| bcftools | 1.25 |
| GATK | 4.6.2.0 |
| hap.py | 0.3.12 (docker.io/jmcdani20/hap.py:v0.3.12) |
| Nextflow | 26.10.9 |
| nf-core/tools | 4.2.2 |
| nf-test | 0.9.5 |

## Reference and answer key

- Reference: GRCh38 no-alt analysis set, GCA_000001405.15.
- Answer key: GIAB v4.2.1, `noinconsistent` trusted-region BED.
- GIAB now marks v4.2.1 as deprecated for HG002 in favour of v5.0q, which is
  still a draft. v4.2.1 remains primary so results compare with published work.

## Decisions

### Aligner: BWA-MEM, not BWA-MEM2

BWA-MEM2 produces the same alignments faster, but building its index peaks near
72 GB of memory, too close to the 62 GB available on Explorer's smaller nodes.
BWA-MEM's index is about 5 GB and built in 55 minutes with 16 GB requested.

### Filter threshold: MQ < 30, not the GATK default of 40

Counting which filters fired on the 10,055 SNPs removed at GATK defaults:
MQ<40 on 7,134; QD<2 on 2,879; SOR>4 on 570; MQRankSum on 125; FS>60 on 69;
ReadPosRankSum on 1. MQ dominated, so it was the only threshold worth moving.

Loosening it to 30 recovered 184 true variants at the cost of 148 extra false
positives, and gave the best F1 of four runs. Recall is weighted above precision
because a missed variant is a missed finding.

The cause is chr21's shared repeat regions with the other acrocentric
chromosomes: about 4.4% of reads map to chrUn_GL000220v1 and
chr22_KI270733v1_random, and reads in those repeats carry low mapping quality.

Tuning stopped after four runs to avoid fitting noise on a single chromosome.
All tuning was done on chr21; chr20 is reserved for the single reported run.

### hap.py: local module with a substituted container

The nf-core hap.py container has no RTG Tools, which `--engine=vcfeval`
requires. A local module in `modules/local/happy` uses
`docker.io/jmcdani20/hap.py:v0.3.12`, which bundles RTG and is the image
DeepVariant's published HG002 benchmarks used, so scores stay comparable with
both the manual tuning runs and published figures.

## Bugs found by the module tests

1. BWA_MEM produced BAMs with no read group, which crashed MarkDuplicates.
   Fixed with `ext.args` in `conf/modules.config`.
2. MarkDuplicates was given the same filename for input and output. Fixed with
   `ext.prefix`.
3. MarkDuplicates produced no BAM index, which HaplotypeCaller needs. Fixed
   with `--CREATE_INDEX true`.
4. The nf-core hap.py container lacks RTG Tools (see above).
5. The nf-core hap.py module passes query before truth on the command line,
   which would have swapped recall and precision.
6. A hard-coded `-l chr21` in the scoring config broke the test fixture and
   would have been wrong for the chr20 run. Replaced with a `score_region`
   parameter.

## Environment notes

- nf-test and conda installs must run on a compute node; the login node's
  memory limit kills them.
- The container profile differs by environment: Apptainer on Explorer, Docker
  in GitHub Actions. It is passed on the command line rather than hard-coded.
- The pipeline takes a prebuilt bwa index via `--bwa_index`, avoiding a
  55-minute rebuild on every run.

## Validation status

The Nextflow pipeline was run on chr21 on 2026-12-23 and reproduced the manual
mq30 result exactly: SNP recall 0.989902, precision 0.989202 (TP 44602, FN 455,
FP 487); indel recall 0.988664, precision 0.990604. Raw QUERY.TOTAL differed by
7 records, all outside the trusted regions, so scores were unaffected.

## Agent layer (2026-12-26)

Five modules under `agent/`, built in dependency order so the model is
constrained by every layer below it before it is introduced:

| Module | Role | AI? |
| --- | --- | --- |
| `metrics.py` | hap.py CSV to structured values | No |
| `gate.py` | Applies the frozen acceptance criteria | No |
| `tools.py` | Five read-only tools, small structured returns | No |
| `checker.py` | Verifies figures in a draft appear in the data | No |
| `agent.py` | The loop | Calls a model |
| `llm.py` | Provider abstraction | — |

Design rule: code decides, the model explains. Anything with a single correct
answer is computed; the model only produces prose and explanation, and a human
signs off.

Provider: Groq, model `openai/gpt-oss-120b`, free tier, checked 2026-12-26.
Free tiers change without notice, so any rerun should confirm the model is still
available. The provider layer is swappable by the `VARVAL_LLM` environment
variable, so the same tools can be run against other models.

### What the checker caught

On one run the model took the "21 of 22" fraction that `get_small_strata`
deliberately returns without percentages, computed a recall from it, and
printed a precision and F1 with no basis in any tool result. The checker
rejected the two fabricated figures. The system prompt was tightened to forbid
deriving figures from fractions, and held across three subsequent runs.

### Checker limitations, measured

Four rounds of fixes were needed, every one found by running the agent rather
than by inspection: comma separators, space separators, chromosome names
written in words, and Markdown heading numbers. None was a fabrication; the
hard problem is distinguishing labels from claims. Roughly two to four findings
per draft remain, typically all label misclassifications.

The grounded/ambiguous split is weaker than it appears: the overall and
TS_contained rows are near-identical, so most correct citations match more than
one data value. The checker verifies that a figure exists in the data, not that
it is attributed correctly.

### Google Batch: the default compute service account has no roles

The first Batch run failed with "no VM has agent reporting correctly within the
time window 1080 seconds". The VM started but never reported, and the job timed
out after 18 minutes with runDuration 0s.

Cause: on this project the default Compute Engine service account
(<project-number>-compute@developer.gserviceaccount.com) had no IAM bindings at
all. Newer Google projects no longer grant it Editor automatically. Batch VMs
run as that account, so the agent could not report status, read the buckets or
write logs.

Granting batch.agentReporter, storage.objectAdmin, logging.logWriter and
artifactregistry.reader fixed it; the fixture then ran all 15 processes
successfully.

The Nextflow output did not point at this. `gcloud batch jobs describe` did.

Timing: 15m 22s on Batch against ~3 min on Explorer for the same 50 kb fixture,
the difference being per-task VM provisioning.

### Cloud reproducibility, verified (2026-12-27)

The chr20 run was repeated on Google Cloud Batch with the same inputs, read
from Cloud Storage. Compared with the Explorer (SLURM + Apptainer) run:

- hap.py summary identical to six decimal places, including raw TP/FN/FP counts
  and Ti/Tv ratios
- `bcftools isec` on the two normalised VCFs: 0 records private to either run,
  136,208 shared

Timing: 2h 23m on Batch (9.5 CPU-hours) against 1h 25m on Explorer, the
difference being per-task VM provisioning.

Different scheduler, different container engine, different hardware, identical
variant calls.

### CI reliability: external fetches at startup

CI has failed twice on external service availability rather than on code:

- `get.nf-test.com` returned HTTP 403 (fixed by pinning the installer to a
  specific GitHub release, which also makes the test environment reproducible)
- the nf-test plugin registry at raw.githubusercontent.com returned HTTP 503,
  twice (mitigated by caching `.nf-test/plugins` between runs)

Both are fetches made at startup, before any test runs. A build is only as
available as the services it reaches out to when it begins.

### Cloud cost

The chromosome 20 run on Google Cloud Batch cost **$0.47** in total: 9.5
CPU-hours on Spot VMs plus about 18 GB of Cloud Storage held for a day. Covered
by the free trial credit, which went from $300.00 to $299.53.

At that rate a whole genome would be roughly $10, scaling by sequence length.

The tradeoff against the university cluster: free at point of use there, but
Batch took 2h 23m against 1h 25m, the difference being per-task VM
provisioning. Spot VMs are cheap and slow to acquire; standard VMs would start
sooner and cost more.

### Measured: what the agent layer is worth (2026-12-28)

Three arms, same model (Groq, openai/gpt-oss-120b), same task, same chr20 data,
five repeats each. Every draft scored by the grounding checker in the same run
that produced it.

| Arm | What it gets | Ungrounded figures (mean) | Figures cited |
| --- | --- | --- | --- |
| `agent` | Five tools, a loop, parsed and PASS-filtered data | 0.80 | 120.4 |
| `no_tools` | The same parsed data, pasted into one prompt | 0.67 | 104.3 |
| `raw_csv` | The hap.py CSVs unparsed, as a person would paste them | **14.20** | 44.0 |

**The parsing and filtering layer accounts for essentially all the benefit.**
Given raw CSVs the model invented ~14 figures per draft (one run produced 40)
while citing far fewer real ones. Several fabrications were traceable: it read
the ALL rows instead of PASS, reporting 21939 and 10714 as results, which is
exactly what `pass_rows()` exists to prevent. Others appear nowhere in the data
and are likely column misalignment in a 70-column file.

**The loop made no measurable difference.** 0.80 against 0.67 is inside the
run-to-run variation, and the single-call arm is nominally better. This is the
expected result for a task where every figure needed is known in advance and
fits in one prompt: there is no question whose answer changes what to ask next,
so the loop has nothing to do.

What this does *not* test, and where the loop is expected to matter:

- data too large to paste — the `raw_csv` arm failed outright at 8,050 tokens
  against the free tier's 8,000 limit, while the tool-based arms fit comfortably
- rules enforced structurally rather than by prompt text — `get_small_strata`
  withholds percentages; in the no-tools arm that is only an instruction, and
  the model has already been observed breaking such an instruction once
- investigative tasks, where what to examine next depends on what was just
  found — diagnosing a failed run rather than describing a passing one
- auditability — the call log records exactly what was consulted

Caveats: two `no_tools` runs failed on the free-tier rate limit, so its mean
rests on three samples. The `raw_csv` arm received only 13 lines of the extended
CSV for the same reason, which understates how much of the real file a model
would have to parse.

Harness: `agent/compare_arms.py`. Raw drafts and scores:
`docs/results/agent_arm_comparison.json`.

### Correction: agent measurement figures were stale (2026-12-29)

The published means for the `agent` (0.80) and `no_tools` (0.67) arms were stale.
They included label false alarms from the SHA-256 typographic-hyphen case, fixed
in the checker after the comparison ran. Re-scoring the saved drafts with the
current checker gives:

| Arm | Published | Current | Successful runs |
| --- | --- | --- | --- |
| `agent` | 0.80 | 0.20 | 5 |
| `no_tools` | 0.67 | 0.00 | 3 (two hit the Groq rate limit) |
| `raw_csv` | 14.20 | 14.20 | 5 |

The raw-CSV figure is unchanged, so the conclusion still holds. The one figure
still flagged in the `agent` arm is a bound ("recall > 0.997", where the data has
0.997934), so it is also a false alarm. `agent_arm_comparison.json` keeps the
scores as recorded at run time.

The same day, the checker stopped skipping whole lines that mention a chromosome,
version, section, table or date, which had let low-precision figures and counts
pass unchecked. This did not change any score on the saved drafts.

## Outstanding

Two requirements in `assets/acceptance_criteria.yaml` are not currently met.
They are recorded here as known gaps, not left as oversights.

- **Confidence intervals.** The criteria require 95% Wilson confidence intervals
  on recall and precision. The validation report does not include them.
- **Run QC.** The `run_qc` block (`mean_coverage_min`, `mapped_reads_min`,
  `duplicate_rate_max`) is never checked by `gate.py`, because `_FLOOR_MAP`
  covers only the four accuracy floors. A PASS verdict therefore says nothing
  about these three limits.

# Filter tuning on chr21

Tuning was done on chr21 only. chr20 is reserved for the single reported run.
Tools: bwa 0.7.19, samtools 1.25, GATK 4.6.2.0, hap.py v0.3.12 (vcfeval engine).
Answer key: GIAB v4.2.1, noinconsistent BED. Truth totals in trusted regions: 45,057 SNPs, 7,675 indels.
Scores are hap.py PASS rows.

| Run | SNP thresholds | Recall | Precision | FN | FP | F1 |
| --- | --- | --- | --- | --- | --- | --- |
| raw | none | 0.9908 | 0.9851 | 413 | 675 | 0.9880 |
| sor3 | GATK defaults (MQ<40, SOR>3) | 0.9842 | 0.9931 | 710 | 309 | 0.9886 |
| sor4 | MQ<40, SOR>4 | 0.9858 | 0.9924 | 639 | 339 | 0.9891 |
| mq30 | MQ<30, SOR>4 (chosen) | 0.9899 | 0.9892 | 455 | 487 | 0.9896 |

Indels were unchanged across runs (recall 0.9887, precision 0.9906) because GATK's
indel thresholds (FS>200, SOR>10) filtered only 344 of 15,459 calls.

## Why MQ was the threshold tuned

Counting which filters fired on the 10,055 filtered SNPs at GATK defaults:
MQ<40 fired on 7,134; QD<2 on 2,879; SOR>4 on 570; MQRankSum on 125; FS>60 on 69;
ReadPosRankSum on 1. MQ dominated, so it was the only threshold worth moving.

This fits the alignment: chr21 shares large repeat regions with the other acrocentric
chromosomes, and about 4.4% of reads mapped to chrUn_GL000220v1 and
chr22_KI270733v1_random. Reads in those repeats carry low mapping quality, which
lowers MQ at real variants there.

## Choice

MQ<30 was chosen. Against MQ<40 it recovered 184 true variants for 148 extra false
positives, and gives the best F1 of the four runs. Recall is weighted above precision
because a missed variant is a missed finding.

Ts/Tv of kept SNPs rose from 1.849 (unfiltered) to 1.95 at MQ<40, independent evidence
that filtering removes mostly noise. Truth set Ts/Tv is 2.148.

Tuning stopped after four runs to avoid fitting noise on a single chromosome.

## Pipeline reproduces the hand-run result

The Nextflow pipeline was run on chr21 on 2026-12-23 and reproduced the manual
mq30 result exactly: SNP recall 0.989902, precision 0.989202 (TP 44602, FN 455,
FP 487); indel recall 0.988664, precision 0.990604. Raw QUERY.TOTAL differed by
7 records, all outside the trusted regions, so scores were unaffected.


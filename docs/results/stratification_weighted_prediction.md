# Stratification-weighted prediction (required by acceptance_criteria.yaml)

chr21 per-stratum recall applied to chr20 region composition, using the two
non-overlapping strata that partition the genome (notinalldifficultregions and
alldifficultregions). The finer strata overlap and cannot be summed.

| Type | Predicted from chr21 | Actual chr20 | Difference |
| --- | --- | --- | --- |
| SNP | 0.9918 | 0.9935 | +0.0016 |
| Indel | 0.9880 | 0.9912 | +0.0032 |

Composition: chr20 is 15.3% difficult for SNPs (chr21: 19.2%) and 69.9%
difficult for indels (chr21: 66.1%).

For SNPs, roughly half the 0.36-point improvement over chr21 is explained by
chr20's easier region composition; the remaining 0.16 points is a genuine
within-stratum difference. For indels, chr20 had the harder composition and
still scored 0.32 points above prediction.

Both differences are well inside the 0.008 ceiling that would have triggered the
leakage and scoring checklist.

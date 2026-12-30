"""Tests for the grounding checker.

The checker is the only thing standing between a fabricated figure and a signed
report, so these tests try to break it rather than confirm it works.
"""
import pytest

from varval_agent.checker import check, collect_values

# The real chr20 figures, as the agent would be given them.
DATA = collect_values(
    [0.993453, 0.993581, 0.991205, 0.994031],          # recall, precision
    [71333, 70866, 467, 458, 11256, 11157, 99, 67],    # counts
    [0.857877, 0.999189, 0.814687, 0.940397],          # per-stratum
)


def test_accepts_percentages():
    r = check("SNP recall was 99.35%.", DATA)
    assert r.ok and len(r.grounded) == 1


def test_accepts_decimals():
    r = check("SNP recall was 0.993453.", DATA)
    assert r.ok


def test_accepts_thousands_separator():
    r = check("There were 70,866 true positives.", DATA)
    assert r.ok


def test_catches_fabrication():
    r = check("Coverage averaged 42.7x.", DATA)
    assert not r.ok
    assert r.ungrounded[0].text == "42.7"


def test_catches_plausible_fabrication():
    """A wrong figure close to a real one must still fail."""
    r = check("SNP recall was 99.45%.", DATA)
    assert not r.ok


def test_rounding_is_allowed():
    """99.3% should match 0.993453 at the precision given."""
    r = check("SNP recall was 99.3%.", DATA)
    assert r.ok


def test_precision_sets_the_bar():
    """A four-decimal claim must be right to four decimals."""
    assert not check("Recall was 0.9934.", DATA).ok      # actual 0.993453
    assert check("Recall was 0.9935.", DATA).ok


def test_skips_structural_numbers():
    r = check("The chr20 run used GRCh38 and v1.0.1 on 2026-12-24.", DATA)
    assert r.ok and not r.ungrounded


def test_structural_line_still_checks_real_figures():
    """A line naming chr20 must not get a free pass on a fabricated figure."""
    r = check("On chr20, SNP recall was 97.12%.", DATA)
    assert not r.ok, "a fabricated figure hid behind a chromosome name"


def test_flags_ambiguity():
    """71333 appears twice in the data, as truth total for SNPs in two strata."""
    data = collect_values([0.5, 0.5])
    r = check("The value was 0.5.", data)
    assert r.ambiguous and r.ok   # ambiguous does not block


def test_empty_draft():
    r = check("", DATA)
    assert r.ok and not r.grounded


def test_prose_without_numbers():
    r = check("The pipeline met every acceptance criterion.", DATA)
    assert r.ok


def test_non_breaking_space_separator():
    """Models write 70 866 with a non-breaking space; it must still match."""
    assert check("There were 70\u00a0866 true positives.", DATA).ok


def test_thin_space_separator():
    assert check("There were 70\u2009866 true positives.", DATA).ok


def test_plain_space_separator():
    assert check("There were 70 866 true positives.", DATA).ok


def test_long_number_with_separators():
    data = collect_values([1234567])
    assert check("The count was 1 234 567.", data).ok


def test_separator_fix_does_not_mask_fabrication():
    """Joining digits must not accidentally create a matching number."""
    assert not check("There were 70 999 true positives.", DATA).ok


def test_chromosome_written_in_words():
    """'chromosome 20' and 'chromosome-20' name a chromosome, not a result."""
    assert check("The chromosome 20 run passed.", DATA).ok
    assert check("The chromosome\u201120 run passed.", DATA).ok
    assert check("Chromosome-20 metrics follow.", DATA).ok


def test_sha256_is_not_a_measurement():
    assert check("Criteria file sha256 fc33a9fc0ef332fe.", DATA).ok


def test_label_skipping_does_not_hide_a_fabrication():
    """A line naming a chromosome must still have its real figures checked."""
    assert not check("On chromosome 20, SNP recall was 94.12%.", DATA).ok


def test_markdown_heading_numbers_ignored():
    """Section numbers in headings are structure, not measurements."""
    assert check("### 2. Headline performance", DATA).ok
    assert check("#### 3.1. Stratified contexts", DATA).ok


def test_heading_with_a_real_figure_is_still_checked():
    """A heading quoting a fabricated figure must not pass."""
    assert not check("### 2. Recall was 91.40%", DATA).ok


def test_sha256_inline():
    assert check("See the criteria file sha256 digest for provenance.", DATA).ok


def test_decimal_grouping_separator():
    """Models also group digits after the decimal point: 0.999 189."""
    assert check("Recall was 0.999 189.", DATA + [0.999189]).ok
    assert check("Recall was 0.999\u2009189.", DATA + [0.999189]).ok


def test_decimal_grouping_does_not_mask_fabrication():
    assert not check("Recall was 0.912 345.", DATA).ok


def test_sha256_digest_in_backticks():
    """The literal string 'SHA-256 = `fc33...`' must not be read as a figure."""
    line = "The criteria file (SHA-256 = `fc33a9fc0ef332fe7737f272b08d3f9f`)."
    assert check(line, DATA).ok


def test_sha256_with_equals():
    assert check("SHA-256 = fc33a9fc0ef332fe.", DATA).ok


def test_sha256_with_typographic_hyphen():
    """Models write SHA\u2011256 with a non-breaking hyphen, not ASCII '-'."""
    line = "The criteria file (SHA\u2011256 = `fc33a9fc0ef332fe`)."
    assert check(line, DATA).ok


def test_low_precision_figure_on_chromosome_line_is_checked():
    """A one-decimal percentage must not escape by sharing a line with chr20."""
    r = check("On chr20, SNP recall was 97.1%.", DATA)
    assert [f.text for f in r.ungrounded] == ["97.1%"]


def test_count_on_chromosome_line_is_checked():
    """An integer count must not escape by sharing a line with chr20."""
    r = check("On chr20 there were 999 false positives.", DATA)
    assert [f.text for f in r.ungrounded] == ["999"]

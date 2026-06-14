//! Small, dependency-free display helpers.

/// Shorten a hex string for display by keeping the first and last `keep`
/// characters and replacing the middle with a Unicode ellipsis.
///
/// If `hex` is longer than `2 * keep` it becomes `"<first keep>…<last keep>"`;
/// otherwise it is returned unchanged. This is the Rust analogue of the
/// explorer's `shortDigest` — same compact `head…tail` shape, but with a
/// single symmetric `keep` rather than separate head/tail lengths.
pub fn truncate_middle(hex: &str, keep: usize) -> String {
    // Count chars rather than bytes and slice on char boundaries so an
    // accidental non-ASCII input can never panic the display path.
    let chars: Vec<char> = hex.chars().collect();
    if chars.len() > 2 * keep {
        let head: String = chars[..keep].iter().collect();
        let tail: String = chars[chars.len() - keep..].iter().collect();
        format!("{head}…{tail}")
    } else {
        hex.to_string()
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn long_input_truncates() {
        // 16 chars, keep 4 -> first 4 + ellipsis + last 4
        assert_eq!(truncate_middle("0123456789abcdef", 4), "0123…cdef");
    }

    #[test]
    fn short_input_returned_unchanged() {
        // 7 chars is not longer than 2*4=8, so unchanged
        assert_eq!(truncate_middle("0123456", 4), "0123456");
    }

    #[test]
    fn exact_boundary_returned_unchanged() {
        // len == 2*keep is not *longer* than 2*keep, so unchanged
        assert_eq!(truncate_middle("01234567", 4), "01234567");
    }

    #[test]
    fn one_past_boundary_truncates() {
        // len == 2*keep + 1 is the first length that truncates
        assert_eq!(truncate_middle("012345678", 4), "0123…5678");
    }

    #[test]
    fn empty_string_returned_unchanged() {
        assert_eq!(truncate_middle("", 4), "");
        assert_eq!(truncate_middle("", 0), "");
    }

    #[test]
    fn keep_zero_fully_elides_nonempty() {
        // keep == 0 means keep nothing: any non-empty input collapses to
        // the lone ellipsis marker.
        assert_eq!(truncate_middle("abcd", 0), "…");
    }

    #[test]
    fn non_ascii_input_does_not_panic() {
        // The signature accepts arbitrary &str; char-boundary slicing must
        // never panic even on multi-byte codepoints.
        assert_eq!(truncate_middle("ααααββββ", 2), "αα…ββ");
    }
}

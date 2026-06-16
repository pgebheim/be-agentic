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

/// Returns `true` iff `s` is non-empty and every character is a hexadecimal
/// digit (`0-9`, `a-f`, or `A-F`). The empty string is not valid hex.
pub fn is_hex(s: &str) -> bool {
    !s.is_empty() && s.chars().all(|c| c.is_ascii_hexdigit())
}

/// Encode `bytes` as a lowercase hex string: each byte becomes two digits,
/// e.g. `[0xde, 0xad]` → `"dead"`. An empty slice yields `""`. This is the
/// counterpart to [`is_hex`] — its output always satisfies `is_hex` when
/// `bytes` is non-empty.
pub fn to_hex(bytes: &[u8]) -> String {
    use std::fmt::Write as _;
    let mut s = String::with_capacity(bytes.len() * 2);
    for b in bytes {
        // Writing to a String is infallible, so the result can't error.
        let _ = write!(s, "{b:02x}");
    }
    s
}

/// Render a byte count in binary (1024-based) units: `B`, `KiB`, `MiB`,
/// `GiB`, `TiB`. Whole bytes are printed without a decimal (e.g. `512 B`);
/// larger units get one decimal place (e.g. `1.5 KiB`, `1.0 MiB`).
///
/// The unit is the largest whose threshold `n` reaches, capped at `TiB` so
/// very large counts stay readable rather than overflowing into unlabeled
/// units.
pub fn format_bytes(n: u64) -> String {
    const UNITS: [&str; 4] = ["KiB", "MiB", "GiB", "TiB"];
    if n < 1024 {
        return format!("{n} B");
    }
    let mut value = n as f64 / 1024.0;
    let mut unit_idx = 0usize;
    for i in 1..4 {
        if value < 1024.0 {
            break;
        }
        value /= 1024.0;
        unit_idx = i;
    }
    // `{:.1}` rounds half-up, so a value in [1023.95, 1024.0) would render
    // as "1024.0" in the current unit.  Promote one step to avoid that, but
    // only when we are not already at TiB (index 3).
    if unit_idx < 3 && format!("{value:.1}") == "1024.0" {
        value /= 1024.0;
        unit_idx += 1;
    }
    format!("{value:.1} {}", UNITS[unit_idx])
}

/// Render a duration in seconds as a compact `"1h 2m 3s"` string.
/// Leading zero components are omitted; when no hours component is present,
/// a trailing zero-seconds component is also omitted (e.g. `60` → `"1m"`).
/// When hours are present the full `h m s` block is always shown
/// (e.g. `3660` → `"1h 1m 0s"`). A zero duration renders as `"0s"`.
///
/// Only hours, minutes, and seconds are produced; durations spanning days
/// roll up into the hours component (e.g. `90000` → `"25h 0m 0s"`).
pub fn format_duration(secs: u64) -> String {
    let hours = secs / 3600;
    let minutes = (secs % 3600) / 60;
    let seconds = secs % 60;

    let mut parts: Vec<String> = Vec::new();
    if hours > 0 {
        parts.push(format!("{hours}h"));
    }
    // Once an hours component is shown, the minutes component is kept even
    // when zero so the form reads as a contiguous `h m s` block.
    if minutes > 0 || hours > 0 {
        parts.push(format!("{minutes}m"));
    }
    // Seconds are shown when non-zero, when no larger component exists (so a
    // sub-minute duration still renders), or whenever hours are present (so
    // an `h m s` block stays contiguous rather than ending at `1h 0m`).
    if seconds > 0 || hours > 0 || parts.is_empty() {
        parts.push(format!("{seconds}s"));
    }
    parts.join(" ")
}

/// Summarize a transfer of `bytes` over `secs` seconds as a human-readable
/// `"<size> in <duration>"` string, e.g. `humanize_throughput(1536, 90)` →
/// `"1.5 KiB in 1m 30s"`.
///
/// Composes [`format_bytes`] and [`format_duration`] rather than
/// re-implementing either, so the size and duration rendering stay in lock-
/// step with those helpers.
pub fn humanize_throughput(bytes: u64, secs: u64) -> String {
    format!("{} in {}", format_bytes(bytes), format_duration(secs))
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

    #[test]
    fn valid_hex_lowercase_is_true() {
        assert!(is_hex("0123456789abcdef"));
    }

    #[test]
    fn empty_string_is_not_hex() {
        assert!(!is_hex(""));
    }

    #[test]
    fn non_hex_chars_are_false() {
        assert!(!is_hex("12xy"));
        assert!(!is_hex("deadbeefg"));
        assert!(!is_hex("0x1234")); // the `x` prefix is not a hex digit
        assert!(!is_hex("12 34")); // whitespace is not a hex digit
    }

    #[test]
    fn mixed_case_is_true() {
        assert!(is_hex("DeadBeef"));
        assert!(is_hex("aF09"));
    }

    #[test]
    fn empty_slice_is_empty_string() {
        assert_eq!(to_hex(&[]), "");
    }

    #[test]
    fn single_byte_is_two_digits() {
        assert_eq!(to_hex(&[0x00]), "00");
        assert_eq!(to_hex(&[0x0f]), "0f");
        assert_eq!(to_hex(&[0xff]), "ff");
    }

    #[test]
    fn multi_byte_concatenates() {
        assert_eq!(to_hex(&[0xde, 0xad]), "dead");
        assert_eq!(to_hex(&[0xde, 0xad, 0xbe, 0xef]), "deadbeef");
    }

    #[test]
    fn output_is_lowercase() {
        // Bytes whose hex digits include a-f must render lowercase.
        let s = to_hex(&[0xab, 0xcd, 0xef]);
        assert_eq!(s, "abcdef");
        assert_eq!(s, s.to_lowercase());
    }

    #[test]
    fn round_trips_through_is_hex() {
        // Anything to_hex emits for a non-empty slice is valid hex.
        assert!(is_hex(&to_hex(&[
            0x01, 0x23, 0x45, 0x67, 0x89, 0xab, 0xcd, 0xef
        ])));
    }

    #[test]
    fn bytes_zero() {
        assert_eq!(format_bytes(0), "0 B");
    }

    #[test]
    fn bytes_under_one_kib_stay_in_bytes() {
        assert_eq!(format_bytes(512), "512 B");
        assert_eq!(format_bytes(1023), "1023 B");
    }

    #[test]
    fn bytes_kib_one_decimal() {
        assert_eq!(format_bytes(1536), "1.5 KiB");
    }

    #[test]
    fn bytes_mib_one_decimal() {
        assert_eq!(format_bytes(1_048_576), "1.0 MiB");
    }

    #[test]
    fn bytes_caps_at_tib() {
        // Beyond TiB the unit stays TiB rather than rolling into an
        // unlabeled larger unit.
        assert_eq!(format_bytes(1024u64.pow(4)), "1.0 TiB");
        assert_eq!(format_bytes(1024u64.pow(5)), "1024.0 TiB");
    }

    #[test]
    fn duration_zero() {
        assert_eq!(format_duration(0), "0s");
    }

    #[test]
    fn duration_seconds_only() {
        assert_eq!(format_duration(45), "45s");
    }

    #[test]
    fn duration_minutes_and_seconds() {
        assert_eq!(format_duration(90), "1m 30s");
    }

    #[test]
    fn duration_full_hms() {
        assert_eq!(format_duration(3661), "1h 1m 1s");
    }

    #[test]
    fn duration_hours_keep_zero_minutes() {
        // With hours present, a zero-minute component is still shown.
        assert_eq!(format_duration(3600), "1h 0m 0s");
        assert_eq!(format_duration(90_000), "25h 0m 0s");
    }

    #[test]
    fn throughput_composes_size_and_duration() {
        assert_eq!(humanize_throughput(1536, 90), "1.5 KiB in 1m 30s");
    }

    #[test]
    fn throughput_zero() {
        assert_eq!(humanize_throughput(0, 0), "0 B in 0s");
    }

    #[test]
    fn throughput_matches_its_components() {
        // The composed form must equal "<format_bytes> in <format_duration>"
        // for arbitrary inputs — proving it delegates rather than duplicates.
        for (b, s) in [(0u64, 0u64), (2_097_152, 3661), (1023, 45)] {
            assert_eq!(
                humanize_throughput(b, s),
                format!("{} in {}", format_bytes(b), format_duration(s))
            );
        }
    }

    #[test]
    fn bytes_near_mib_boundary_promotes_to_mib() {
        // 1_048_575 = 1 MiB - 1 byte; {:.1} would render "1024.0 KiB"
        // without promotion — verify we get "1.0 MiB" instead.
        assert_eq!(format_bytes(1_048_575), "1.0 MiB");
    }

    #[test]
    fn bytes_near_gib_boundary_promotes_to_gib() {
        // 1_073_741_823 = 1 GiB - 1 byte; same rounding edge at MiB→GiB.
        assert_eq!(format_bytes(1_073_741_823), "1.0 GiB");
    }

    #[test]
    fn bytes_u64_max_stays_in_tib_and_does_not_panic() {
        let s = format_bytes(u64::MAX);
        assert!(s.ends_with(" TiB"), "expected TiB suffix, got: {s}");
    }

    #[test]
    fn duration_minutes_only_omits_trailing_seconds() {
        // Exactly 60 seconds: hours=0, minutes=1, seconds=0.
        // No hours component, so the trailing 0s is suppressed → "1m".
        assert_eq!(format_duration(60), "1m");
    }
}

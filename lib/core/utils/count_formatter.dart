/// Formats social counts (followers, following, likes, comments) compactly.
///
/// Counts below 1,000 are shown verbatim; 1,000+ use `K` (e.g. `1100` -> `1.1K`)
/// and 1,000,000+ use `M`.
String formatCompactCount(int count) {
  if (count < 0) return '0';
  if (count >= 1000000) {
    final v = count / 1000000;
    final formatted = v >= 100 ? v.toStringAsFixed(0) : v.toStringAsFixed(1);
    return '${_trimTrailingZero(formatted)}M';
  }
  if (count >= 1000) {
    final v = count / 1000;
    final formatted = v >= 100 ? v.toStringAsFixed(0) : v.toStringAsFixed(1);
    return '${_trimTrailingZero(formatted)}K';
  }
  return '$count';
}

String _trimTrailingZero(String value) =>
    value.endsWith('.0') ? value.substring(0, value.length - 2) : value;

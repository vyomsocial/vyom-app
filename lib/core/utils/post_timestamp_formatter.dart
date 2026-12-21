import 'package:intl/intl.dart';

/// Formats backend UTC post timestamps into the viewer's local timezone.
/// Never fabricates a timestamp when the input is null, empty, or invalid.
abstract final class PostTimestampFormatter {
  static final RegExp _tzSuffixPattern = RegExp(r'(Z|[+-]\d{2}:?\d{2})$');

  static DateTime? parseUtcTimestamp(Object? raw) {
    if (raw == null) return null;
    if (raw is DateTime) return raw.toUtc();
    final trimmed = raw.toString().trim();
    if (trimmed.isEmpty) return null;
    final hasZone = _tzSuffixPattern.hasMatch(trimmed);
    final normalized = hasZone ? trimmed : '${trimmed.replaceFirst(' ', 'T')}Z';
    final parsed = DateTime.tryParse(normalized) ?? DateTime.tryParse(trimmed);
    return parsed?.toUtc();
  }

  static String formatRelative(Object? raw, {DateTime? now}) {
    final utc = parseUtcTimestamp(raw);
    if (utc == null) return '';
    final local = utc.toLocal();
    final currentLocal = (now ?? DateTime.now()).toLocal();
    final diff = currentLocal.difference(local);

    if (diff.inSeconds < 60) {
      return 'Just now';
    }
    if (diff.inMinutes < 60) {
      return '${diff.inMinutes}m ago';
    }
    if (diff.inHours < 24) {
      return '${diff.inHours}h ago';
    }
    final localDate = DateTime(local.year, local.month, local.day);
    final currentDate = DateTime(
      currentLocal.year,
      currentLocal.month,
      currentLocal.day,
    );
    final dayDiff = currentDate.difference(localDate).inDays;
    if (dayDiff == 1) {
      return 'Yesterday';
    }
    if (dayDiff > 1 && dayDiff < 7) {
      return '${dayDiff}d ago';
    }
    return DateFormat('d MMM yyyy').format(local);
  }

  static String formatFullLocal(Object? raw) {
    final utc = parseUtcTimestamp(raw);
    if (utc == null) return '';
    return DateFormat('d MMM yyyy, h:mm a').format(utc.toLocal());
  }
}

import 'package:intl/intl.dart';

/// Formats raw ISO timestamps or date strings (e.g. "2026-11-16T07:30:00.000Z")
/// into a clean, human-readable format (e.g. "16 Nov 2026, 12:30 PM").
String formatMeetupDateTime(String? raw, {String fallback = "No Time"}) {
  if (raw == null || raw.trim().isEmpty) return fallback;
  final trimmed = raw.trim();
  final parsed = DateTime.tryParse(trimmed);
  if (parsed != null) {
    return DateFormat('d MMM yyyy, h:mm a').format(parsed.toLocal());
  }
  return trimmed;
}

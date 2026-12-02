String _pad2(int n) => n.toString().padLeft(2, '0');

DateTime epochHoursToDateTime(double hours) {
  final ms = (hours * 3600000.0).round();
  return DateTime.fromMillisecondsSinceEpoch(ms);
}

double dateTimeToEpochHours(DateTime dt) =>
    dt.millisecondsSinceEpoch / 3600000.0;

String formatEpochHours(double hours) {
  if (!hours.isFinite) return '--';
  final d = epochHoursToDateTime(hours);
  return '${d.year}/${_pad2(d.month)}/${_pad2(d.day)} ${_pad2(d.hour)}:${_pad2(d.minute)}';
}

String formatCompactDateTimeFromMs(int ms) {
  final d = DateTime.fromMillisecondsSinceEpoch(ms);
  return '${d.month}/${d.day} ${_pad2(d.hour)}:${_pad2(d.minute)}';
}

String formatCompactDateTimeFromHours(double hours) {
  if (!hours.isFinite) return '--';
  return formatCompactDateTimeFromMs((hours * 3600000.0).round());
}

String formatDateGroup(double epochSec) {
  final d = DateTime.fromMillisecondsSinceEpoch((epochSec * 1000.0).round());
  return '${d.year}/${_pad2(d.month)}/${_pad2(d.day)}';
}

String formatDayKey(DateTime dt) =>
    '${dt.year}-${_pad2(dt.month)}-${_pad2(dt.day)}';

String formatDayDisplay(DateTime dt) =>
    '${dt.year}/${_pad2(dt.month)}/${_pad2(dt.day)}';

DateTime parseDayKey(String dayKey) {
  final parts = dayKey.split(RegExp(r'[-/]'));
  if (parts.length == 3) {
    final y = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    final d = int.tryParse(parts[2]);
    if (y != null && m != null && d != null) {
      return DateTime(y, m, d);
    }
  }
  final now = DateTime.now();
  return DateTime(now.year, now.month, now.day);
}

String formatTimeHM(double epochSec) {
  final d = DateTime.fromMillisecondsSinceEpoch((epochSec * 1000.0).round());
  return '${_pad2(d.hour)}:${_pad2(d.minute)}';
}

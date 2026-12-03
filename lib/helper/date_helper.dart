import 'package:intl/intl.dart';

class DateHelper {
  static final DateFormat _display = DateFormat('dd MMM yyyy');

  /// 2026-12-01 -> "01 Dec 2026". Returns "—" for null.
  static String format(DateTime? date) =>
      date == null ? '—' : _display.format(date);

  static DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

  /// Inclusive check on calendar days.
  static bool isWithinRange(DateTime? date, DateTime? from, DateTime? to) {
    if (from == null && to == null) return true;
    if (date == null) return false;
    final d = dateOnly(date);
    if (from != null && d.isBefore(dateOnly(from))) return false;
    if (to != null && d.isAfter(dateOnly(to))) return false;
    return true;
  }
}

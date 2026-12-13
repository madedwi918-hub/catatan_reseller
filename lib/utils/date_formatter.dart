import 'package:intl/intl.dart';

/// Utility for formatting local dates used in orders and monthly reports.
class DateFormatter {
  DateFormatter._();

  static final DateFormat _isoDateFormat = DateFormat('yyyy-MM-dd');
  static final DateFormat _monthKeyFormat = DateFormat('yyyy-MM');

  static const List<String> _monthNamesId = [
    'Januari',
    'Februari',
    'Maret',
    'April',
    'Mei',
    'Juni',
    'Juli',
    'Agustus',
    'September',
    'Oktober',
    'November',
    'Desember',
  ];

  /// Formats [date] in local `yyyy-MM-dd` format.
  static String formatIsoDate(DateTime date) {
    return _isoDateFormat.format(date);
  }

  /// Returns today's local date in `yyyy-MM-dd` format.
  static String todayIsoDate() {
    return formatIsoDate(DateTime.now());
  }

  /// Formats [date] into `yyyy-MM` month key.
  static String formatMonthKey(DateTime date) {
    return _monthKeyFormat.format(date);
  }

  /// Formats [date] as Indonesian month and year (e.g. `Desember 2026`).
  static String formatIndonesianMonthYear(DateTime date) {
    return '${_monthNamesId[date.month - 1]} ${date.year}';
  }
}

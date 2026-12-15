import 'package:flutter/foundation.dart';

import '../database/report_dao.dart';
import '../services/report_service.dart';
import '../utils/date_formatter.dart';

/// State manager for monthly profit reports, top-selling products, and 6-month profit chart.
class LaporanProvider extends ChangeNotifier {
  LaporanProvider({ReportService? reportService, DateTime? initialMonth})
    : _reportService = reportService ?? ReportService(),
      _selectedMonth = DateTime(
        (initialMonth ?? DateTime.now()).year,
        (initialMonth ?? DateTime.now()).month,
      );

  final ReportService _reportService;

  DateTime _selectedMonth;
  LaporanBulanan? _laporan;
  List<LabaBulananPoint> _trenLaba = const [];
  bool _isLoading = false;
  String? _error;
  int _requestVersion = 0;
  bool _disposed = false;

  DateTime get selectedMonth => _selectedMonth;
  String get monthKey => DateFormatter.formatMonthKey(_selectedMonth);
  String get monthLabel =>
      DateFormatter.formatIndonesianMonthYear(_selectedMonth);
  LaporanBulanan? get laporan => _laporan;
  List<LabaBulananPoint> get trenLaba => _trenLaba;
  bool get isLoading => _isLoading;
  String? get error => _error;

  void _safeNotify() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  /// Loads monthly report and 6-month profit trend for [selectedMonth].
  Future<void> loadLaporan() async {
    final currentVersion = ++_requestVersion;
    final key = monthKey;

    _isLoading = true;
    _error = null;
    _safeNotify();

    try {
      final result = await _reportService.getLaporanBulanan(key);
      final tren = await _reportService.getTrenLabaBulanan(
        anchorMonth: _selectedMonth,
        jumlahBulan: 6,
      );
      if (_disposed || currentVersion != _requestVersion) return;

      _laporan = result;
      _trenLaba = tren;
      _isLoading = false;
      _safeNotify();
    } catch (e) {
      if (_disposed || currentVersion != _requestVersion) return;

      _isLoading = false;
      _error = 'Gagal memuat laporan bulanan: $e';
      _safeNotify();
    }
  }

  /// Moves the selected month by [deltaMonths] and reloads.
  Future<void> changeMonth(int deltaMonths) {
    _selectedMonth = DateTime(
      _selectedMonth.year,
      _selectedMonth.month + deltaMonths,
    );
    return loadLaporan();
  }

  /// Selects a month by `yyyy-MM` key and reloads.
  Future<void> selectMonthKey(String yearMonth) async {
    final parts = yearMonth.split('-');
    if (parts.length != 2) return;
    final year = int.tryParse(parts[0]);
    final month = int.tryParse(parts[1]);
    if (year == null || month == null) return;
    _selectedMonth = DateTime(year, month);
    await loadLaporan();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

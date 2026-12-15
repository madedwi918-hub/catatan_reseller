import 'package:flutter/foundation.dart';

import '../database/report_dao.dart';
import '../services/report_service.dart';
import '../utils/date_formatter.dart';

/// State manager for Dashboard summary metrics.
class DashboardProvider extends ChangeNotifier {
  DashboardProvider({ReportService? reportService, DateTime? currentMonth})
    : _reportService = reportService ?? ReportService(),
      _currentMonth = DateTime(
        (currentMonth ?? DateTime.now()).year,
        (currentMonth ?? DateTime.now()).month,
      );

  final ReportService _reportService;

  final DateTime _currentMonth;
  RingkasanDashboard? _ringkasan;
  bool _isLoading = false;
  String? _error;
  int _requestVersion = 0;
  bool _disposed = false;

  DateTime get currentMonth => _currentMonth;
  String get monthLabel =>
      DateFormatter.formatIndonesianMonthYear(_currentMonth);
  RingkasanDashboard? get ringkasan => _ringkasan;
  bool get isLoading => _isLoading;
  String? get error => _error;

  void _safeNotify() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  /// Loads available stock, active orders, and current-month net profit.
  Future<void> loadDashboard() async {
    final currentVersion = ++_requestVersion;
    final key = DateFormatter.formatMonthKey(_currentMonth);

    _isLoading = true;
    _error = null;
    _safeNotify();

    try {
      final result = await _reportService.getRingkasanDashboard(yearMonth: key);
      if (_disposed || currentVersion != _requestVersion) return;

      _ringkasan = result;
      _isLoading = false;
      _safeNotify();
    } catch (e) {
      if (_disposed || currentVersion != _requestVersion) return;

      _isLoading = false;
      _error = 'Gagal memuat ringkasan dashboard: $e';
      _safeNotify();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

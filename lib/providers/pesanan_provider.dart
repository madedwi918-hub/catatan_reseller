import 'package:flutter/foundation.dart';

import '../database/pesanan_dao.dart';
import '../models/pesanan.dart';
import '../services/business_rules.dart';
import '../services/pesanan_service.dart';

/// State manager for order listing, filtering, creation, and status transitions.
class PesananProvider extends ChangeNotifier {
  PesananProvider({
    PesananService? pesananService,
    Future<void> Function()? onDataChanged,
  }) : _pesananService = pesananService ?? PesananService(),
       _onDataChanged = onDataChanged;

  final PesananService _pesananService;
  final Future<void> Function()? _onDataChanged;

  List<PesananDetail> _items = const [];
  StatusPesanan? _selectedStatus;
  bool _isLoading = false;
  bool _isSubmitting = false;
  String? _error;
  int _requestVersion = 0;
  bool _disposed = false;

  List<PesananDetail> get items => _items;
  StatusPesanan? get selectedStatus => _selectedStatus;
  bool get isLoading => _isLoading;
  bool get isSubmitting => _isSubmitting;
  String? get error => _error;

  void _safeNotify() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  /// Loads orders optionally filtered by [status] (or clears filter when [clearStatus] is true).
  Future<void> loadPesanan({
    StatusPesanan? status,
    bool clearStatus = false,
  }) async {
    final activeStatus = clearStatus ? null : (status ?? _selectedStatus);
    _selectedStatus = activeStatus;
    final currentVersion = ++_requestVersion;

    _isLoading = true;
    _error = null;
    _safeNotify();

    try {
      final results = await _pesananService.getAllWithProduk(
        status: activeStatus,
      );
      if (_disposed || currentVersion != _requestVersion) return;

      _items = results;
      _isLoading = false;
      _safeNotify();
    } catch (e) {
      if (_disposed || currentVersion != _requestVersion) return;

      _isLoading = false;
      _error = 'Gagal memuat daftar pesanan: $e';
      _safeNotify();
    }
  }

  /// Fetches the latest [PesananDetail] for [pesananId].
  Future<PesananDetail?> getDetailById(int pesananId) {
    return _pesananService.getDetailById(pesananId);
  }

  /// Creates an order atomically, refreshes list, and notifies dependent providers.
  Future<int> createPesanan({
    required int produkId,
    required int jumlah,
    required String marketplace,
    String? tanggalPesan,
  }) async {
    if (_isSubmitting) {
      throw StateError('Proses pencatatan pesanan sedang berlangsung.');
    }

    _isSubmitting = true;
    _safeNotify();

    try {
      final id = await _pesananService.createPesanan(
        produkId: produkId,
        jumlah: jumlah,
        marketplace: marketplace,
        tanggalPesan: tanggalPesan,
      );
      await loadPesanan();
      await _onDataChanged?.call();
      return id;
    } finally {
      _isSubmitting = false;
      _safeNotify();
    }
  }

  /// Transitions order status (including atomic one-time Retur), refreshes list,
  /// and notifies dependent providers (Produk, Dashboard, Laporan).
  Future<void> updateStatus({
    required int pesananId,
    required StatusPesanan statusBaru,
    String? tanggalSelesai,
  }) async {
    if (_isSubmitting) {
      throw StateError('Proses perubahan status sedang berlangsung.');
    }

    _isSubmitting = true;
    _safeNotify();

    try {
      await _pesananService.updateStatus(
        pesananId: pesananId,
        statusBaru: statusBaru,
        tanggalSelesai: tanggalSelesai,
      );
      await loadPesanan();
      await _onDataChanged?.call();
    } finally {
      _isSubmitting = false;
      _safeNotify();
    }
  }

  List<StatusPesanan> allowedNextStatuses(StatusPesanan current) {
    return _pesananService.allowedNextStatuses(current);
  }

  RingkasanLabaPesanan hitungEstimasi({
    required int hargaModal,
    required int hargaJual,
    required int jumlah,
  }) {
    return _pesananService.hitungEstimasi(
      hargaModal: hargaModal,
      hargaJual: hargaJual,
      jumlah: jumlah,
    );
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

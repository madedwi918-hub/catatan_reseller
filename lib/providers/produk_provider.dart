import 'package:flutter/foundation.dart';

import '../models/produk.dart';
import '../services/produk_service.dart';

/// State manager for product list, search, and CRUD operations.
class ProdukProvider extends ChangeNotifier {
  ProdukProvider({
    ProdukService? produkService,
    Future<void> Function()? onDataChanged,
  }) : _produkService = produkService ?? ProdukService(),
       _onDataChanged = onDataChanged;

  final ProdukService _produkService;
  final Future<void> Function()? _onDataChanged;

  List<Produk> _items = const [];
  String _searchQuery = '';
  bool _isLoading = false;
  bool _isSubmitting = false;
  bool _isDeleting = false;
  String? _error;
  int _requestVersion = 0;
  bool _disposed = false;

  List<Produk> get items => _items;
  String get searchQuery => _searchQuery;
  bool get isLoading => _isLoading;
  bool get isSubmitting => _isSubmitting;
  bool get isDeleting => _isDeleting;
  String? get error => _error;

  void _safeNotify() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  /// Loads products filtered by [query] (or the current [searchQuery]).
  Future<void> loadProduk({String? query}) async {
    final activeQuery = query ?? _searchQuery;
    _searchQuery = activeQuery;
    final currentVersion = ++_requestVersion;

    _isLoading = true;
    _error = null;
    _safeNotify();

    try {
      final results = await _produkService.getAll(query: activeQuery);
      if (_disposed || currentVersion != _requestVersion) return;

      _items = results;
      _isLoading = false;
      _safeNotify();
    } catch (e) {
      if (_disposed || currentVersion != _requestVersion) return;

      _isLoading = false;
      _error = 'Gagal memuat data produk: $e';
      _safeNotify();
    }
  }

  Future<void> search(String query) => loadProduk(query: query);

  Future<void> clearSearch() => loadProduk(query: '');

  /// Creates a new product, reloads list, and notifies dependent providers.
  Future<int> addProduk(Produk produk) async {
    if (_isSubmitting) {
      throw StateError('Proses penyimpanan sedang berlangsung.');
    }

    _isSubmitting = true;
    _safeNotify();

    try {
      final id = await _produkService.create(produk);
      await loadProduk();
      await _onDataChanged?.call();
      return id;
    } finally {
      _isSubmitting = false;
      _safeNotify();
    }
  }

  /// Updates an existing product, reloads list, and notifies dependent providers.
  Future<int> updateProduk(Produk produk) async {
    if (_isSubmitting) {
      throw StateError('Proses penyimpanan sedang berlangsung.');
    }

    _isSubmitting = true;
    _safeNotify();

    try {
      final count = await _produkService.update(produk);
      await loadProduk();
      await _onDataChanged?.call();
      return count;
    } finally {
      _isSubmitting = false;
      _safeNotify();
    }
  }

  /// Deletes a product without order history, reloads list, and notifies dependent providers.
  Future<int> deleteProduk(int id) async {
    if (_isDeleting) {
      throw StateError('Proses penghapusan sedang berlangsung.');
    }

    _isDeleting = true;
    _safeNotify();

    try {
      final count = await _produkService.delete(id);
      await loadProduk();
      await _onDataChanged?.call();
      return count;
    } finally {
      _isDeleting = false;
      _safeNotify();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

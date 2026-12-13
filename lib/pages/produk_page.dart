import 'package:flutter/material.dart';

import '../database/produk_dao.dart';
import '../models/produk.dart';
import '../utils/rupiah_formatter.dart';
import '../widgets/state_views.dart';

/// Page displaying the searchable list of products with modal, selling price, and stock.
class ProdukPage extends StatefulWidget {
  const ProdukPage({super.key, this.dao});

  final ProdukDao? dao;

  @override
  State<ProdukPage> createState() => _ProdukPageState();
}

class _ProdukPageState extends State<ProdukPage> {
  late final ProdukDao _dao;
  final TextEditingController _searchController = TextEditingController();

  List<Produk> _produkList = const [];
  bool _isLoading = true;
  String? _errorMessage;
  int _requestVersion = 0;

  @override
  void initState() {
    super.initState();
    _dao = widget.dao ?? ProdukDao();
    _loadProduk();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadProduk({String? query}) async {
    final activeQuery = query ?? _searchController.text;
    final currentVersion = ++_requestVersion;

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final results = await _dao.getAll(query: activeQuery);
      if (!mounted || currentVersion != _requestVersion) return;

      setState(() {
        _produkList = results;
        _isLoading = false;
      });
    } catch (error) {
      if (!mounted || currentVersion != _requestVersion) return;

      setState(() {
        _isLoading = false;
        _errorMessage = 'Gagal memuat data produk: $error';
      });
    }
  }

  void _onSearchChanged(String value) {
    _loadProduk(query: value);
  }

  void _clearSearch() {
    _searchController.clear();
    _loadProduk(query: '');
  }

  @override
  Widget build(BuildContext context) {
    final query = _searchController.text.trim();

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: TextField(
            controller: _searchController,
            onChanged: _onSearchChanged,
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              hintText: 'Cari nama produk...',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: query.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'Hapus pencarian',
                      onPressed: _clearSearch,
                      icon: const Icon(Icons.clear),
                    ),
            ),
          ),
        ),
        Expanded(child: _buildBody(query)),
      ],
    );
  }

  Widget _buildBody(String query) {
    if (_isLoading) {
      return const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(),
            SizedBox(height: 12),
            Text('Memuat daftar produk...'),
          ],
        ),
      );
    }

    if (_errorMessage != null) {
      return ErrorStateView(
        message: _errorMessage!,
        onRetry: () => _loadProduk(),
      );
    }

    if (_produkList.isEmpty) {
      if (query.isNotEmpty) {
        return EmptyStateView(
          icon: Icons.search_off_outlined,
          title: 'Produk tidak ditemukan',
          description: 'Tidak ada produk yang cocok dengan "$query".',
          actionLabel: 'Reset Pencarian',
          onAction: _clearSearch,
        );
      }

      return const EmptyStateView(
        icon: Icons.inventory_2_outlined,
        title: 'Belum ada produk',
        description:
            'Daftar produk masih kosong. Tambahkan produk untuk mulai mencatat stok dan penjualan.',
      );
    }

    return RefreshIndicator(
      onRefresh: () => _loadProduk(),
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
        itemCount: _produkList.length,
        separatorBuilder: (_, _) => const SizedBox(height: 10),
        itemBuilder: (context, index) {
          return _ProdukCard(produk: _produkList[index]);
        },
      ),
    );
  }
}

class _ProdukCard extends StatelessWidget {
  const _ProdukCard({required this.produk});

  final Produk produk;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isStokHabis = produk.stok == 0;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    produk.nama,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: isStokHabis
                        ? colorScheme.error.withValues(alpha: 0.12)
                        : colorScheme.primary.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    'Stok: ${produk.stok}',
                    style: theme.textTheme.labelMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                      color: isStokHabis
                          ? colorScheme.error
                          : colorScheme.primary,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _HargaInfo(
                    label: 'Harga Modal',
                    value: RupiahFormatter.format(produk.hargaModal),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _HargaInfo(
                    label: 'Harga Jual',
                    value: RupiahFormatter.format(produk.hargaJual),
                    emphasize: true,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _HargaInfo extends StatelessWidget {
  const _HargaInfo({
    required this.label,
    required this.value,
    this.emphasize = false,
  });

  final String label;
  final String value;
  final bool emphasize;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.bodySmall?.copyWith(
            color: colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.bodyMedium?.copyWith(
            fontWeight: FontWeight.w600,
            color: emphasize ? colorScheme.primary : colorScheme.onSurface,
          ),
        ),
      ],
    );
  }
}

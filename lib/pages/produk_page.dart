import 'package:flutter/material.dart';

import '../database/produk_dao.dart';
import '../models/produk.dart';
import '../utils/rupiah_formatter.dart';
import '../widgets/state_views.dart';
import 'produk_form_page.dart';

/// Page displaying the searchable list of products with CRUD actions.
class ProdukPage extends StatefulWidget {
  const ProdukPage({super.key, this.dao, this.refreshSignal = 0});

  final ProdukDao? dao;
  final int refreshSignal;

  @override
  State<ProdukPage> createState() => _ProdukPageState();
}

class _ProdukPageState extends State<ProdukPage> {
  late final ProdukDao _dao;
  final TextEditingController _searchController = TextEditingController();

  List<Produk> _produkList = const [];
  bool _isLoading = true;
  bool _isDeleting = false;
  String? _errorMessage;
  int _requestVersion = 0;

  @override
  void initState() {
    super.initState();
    _dao = widget.dao ?? ProdukDao();
    _loadProduk();
  }

  @override
  void didUpdateWidget(covariant ProdukPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refreshSignal != widget.refreshSignal) {
      _loadProduk();
    }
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

  Future<void> _openForm({Produk? produk}) async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => ProdukFormPage(produk: produk, dao: _dao),
      ),
    );

    if (saved == true && mounted) {
      await _loadProduk();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            produk == null
                ? 'Produk berhasil ditambahkan.'
                : 'Produk berhasil diperbarui.',
          ),
        ),
      );
    }
  }

  Future<void> _confirmAndDelete(Produk produk) async {
    final id = produk.id;
    if (id == null || _isDeleting) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        final colorScheme = Theme.of(dialogContext).colorScheme;
        return AlertDialog(
          title: const Text('Hapus Produk'),
          content: Text('Yakin ingin menghapus produk "${produk.nama}"?'),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Batal'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: colorScheme.error,
                foregroundColor: colorScheme.onError,
              ),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Hapus'),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !mounted) return;

    setState(() {
      _isDeleting = true;
    });

    try {
      await _dao.delete(id);
      if (!mounted) return;
      await _loadProduk();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Produk "${produk.nama}" berhasil dihapus.')),
      );
    } on ProdukHasHistoryException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(error.message),
          backgroundColor: Theme.of(context).colorScheme.error,
        ),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal menghapus produk: $error'),
          backgroundColor: Theme.of(context).colorScheme.error,
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isDeleting = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final query = _searchController.text.trim();

    return Stack(
      children: [
        Column(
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
        ),
        Positioned(
          right: 16,
          bottom: 16,
          child: FloatingActionButton.extended(
            key: const Key('produk_add_fab'),
            heroTag: 'produk_add_fab',
            onPressed: () => _openForm(),
            icon: const Icon(Icons.add),
            label: const Text('Tambah'),
          ),
        ),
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
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 88),
        itemCount: _produkList.length,
        separatorBuilder: (_, _) => const SizedBox(height: 10),
        itemBuilder: (context, index) {
          final produk = _produkList[index];
          return _ProdukCard(
            produk: produk,
            onEdit: () => _openForm(produk: produk),
            onDelete: _isDeleting ? null : () => _confirmAndDelete(produk),
          );
        },
      ),
    );
  }
}

class _ProdukCard extends StatelessWidget {
  const _ProdukCard({
    required this.produk,
    required this.onEdit,
    required this.onDelete,
  });

  final Produk produk;
  final VoidCallback onEdit;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isStokHabis = produk.stok == 0;

    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onEdit,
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
                  IconButton(
                    tooltip: 'Edit produk',
                    onPressed: onEdit,
                    icon: Icon(Icons.edit_outlined, color: colorScheme.primary),
                    visualDensity: VisualDensity.compact,
                  ),
                  IconButton(
                    tooltip: 'Hapus produk',
                    onPressed: onDelete,
                    icon: Icon(Icons.delete_outline, color: colorScheme.error),
                    visualDensity: VisualDensity.compact,
                  ),
                ],
              ),
            ],
          ),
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

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../database/produk_dao.dart';
import '../models/produk.dart';
import '../providers/produk_provider.dart';
import '../router/app_router.dart';
import '../services/produk_service.dart';
import '../utils/rupiah_formatter.dart';
import '../widgets/state_views.dart';
import 'produk_form_page.dart';

/// Page displaying the searchable list of products with CRUD actions.
class ProdukPage extends StatelessWidget {
  const ProdukPage({super.key, this.dao, this.refreshSignal = 0});

  final ProdukDao? dao;
  final int refreshSignal;

  @override
  Widget build(BuildContext context) {
    final existingProvider = Provider.of<ProdukProvider?>(
      context,
      listen: false,
    );
    final useExisting = existingProvider != null && dao == null;

    if (useExisting) {
      return _ProdukContent(refreshSignal: refreshSignal);
    }

    return ChangeNotifierProvider<ProdukProvider>(
      create: (_) =>
          ProdukProvider(produkService: ProdukService(dao: dao))..loadProduk(),
      child: _ProdukContent(refreshSignal: refreshSignal),
    );
  }
}

class _ProdukContent extends StatefulWidget {
  const _ProdukContent({required this.refreshSignal});

  final int refreshSignal;

  @override
  State<_ProdukContent> createState() => _ProdukContentState();
}

class _ProdukContentState extends State<_ProdukContent> {
  final TextEditingController _searchController = TextEditingController();

  @override
  void didUpdateWidget(covariant _ProdukContent oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refreshSignal != widget.refreshSignal) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        context.read<ProdukProvider>().loadProduk();
      });
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _onSearchChanged(String value) {
    context.read<ProdukProvider>().search(value);
  }

  void _clearSearch() {
    _searchController.clear();
    context.read<ProdukProvider>().clearSearch();
  }

  Future<void> _openForm({Produk? produk}) async {
    final bool? saved;
    if (GoRouter.maybeOf(context) != null) {
      saved = await context.push<bool>(
        produk == null ? AppRoutes.produkTambah : AppRoutes.produkEdit,
        extra: produk,
      );
    } else {
      final provider = context.read<ProdukProvider>();
      saved = await Navigator.of(context).push<bool>(
        MaterialPageRoute(
          builder: (_) => ChangeNotifierProvider<ProdukProvider>.value(
            value: provider,
            child: ProdukFormPage(produk: produk),
          ),
        ),
      );
    }

    if (saved == true && mounted) {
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
    final provider = context.read<ProdukProvider>();
    if (id == null || provider.isDeleting) return;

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

    try {
      await provider.deleteProduk(id);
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
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ProdukProvider>();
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
            Expanded(child: _buildBody(provider, query)),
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

  Widget _buildBody(ProdukProvider provider, String query) {
    if (provider.isLoading) {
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

    if (provider.error != null) {
      return ErrorStateView(
        message: provider.error!,
        onRetry: () => context.read<ProdukProvider>().loadProduk(),
      );
    }

    if (provider.items.isEmpty) {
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
      onRefresh: () => context.read<ProdukProvider>().loadProduk(),
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 88),
        itemCount: provider.items.length,
        separatorBuilder: (_, _) => const SizedBox(height: 10),
        itemBuilder: (context, index) {
          final produk = provider.items[index];
          return _ProdukCard(
            produk: produk,
            onEdit: () => _openForm(produk: produk),
            onDelete: provider.isDeleting
                ? null
                : () => _confirmAndDelete(produk),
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

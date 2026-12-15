import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../database/pesanan_dao.dart';
import '../database/produk_dao.dart';
import '../models/pesanan.dart';
import '../providers/pesanan_provider.dart';
import '../providers/produk_provider.dart';
import '../router/app_router.dart';
import '../services/pesanan_service.dart';
import '../theme/app_theme.dart';
import '../utils/rupiah_formatter.dart';
import '../widgets/state_views.dart';
import 'pesanan_detail_page.dart';
import 'pesanan_form_page.dart';

/// Page displaying the filterable list of orders and navigation to order form & detail.
class PesananPage extends StatelessWidget {
  const PesananPage({
    super.key,
    this.pesananDao,
    this.produkDao,
    this.refreshSignal = 0,
  });

  final PesananDao? pesananDao;
  final ProdukDao? produkDao;
  final int refreshSignal;

  @override
  Widget build(BuildContext context) {
    final existingProvider = Provider.of<PesananProvider?>(
      context,
      listen: false,
    );
    final useExisting = existingProvider != null && pesananDao == null;

    if (useExisting) {
      return _PesananContent(
        produkDao: produkDao,
        refreshSignal: refreshSignal,
      );
    }

    return ChangeNotifierProvider<PesananProvider>(
      create: (_) =>
          PesananProvider(pesananService: PesananService(dao: pesananDao))
            ..loadPesanan(),
      child: _PesananContent(
        produkDao: produkDao,
        refreshSignal: refreshSignal,
      ),
    );
  }
}

class _PesananContent extends StatefulWidget {
  const _PesananContent({this.produkDao, required this.refreshSignal});

  final ProdukDao? produkDao;
  final int refreshSignal;

  @override
  State<_PesananContent> createState() => _PesananContentState();
}

class _PesananContentState extends State<_PesananContent> {
  @override
  void didUpdateWidget(covariant _PesananContent oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refreshSignal != widget.refreshSignal) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        context.read<PesananProvider>().loadPesanan();
      });
    }
  }

  Future<void> _openCreateForm() async {
    final bool? created;
    if (GoRouter.maybeOf(context) != null && widget.produkDao == null) {
      created = await context.push<bool>(AppRoutes.pesananTambah);
    } else {
      final pesananProvider = context.read<PesananProvider>();
      final produkProvider = Provider.of<ProdukProvider?>(
        context,
        listen: false,
      );
      created = await Navigator.of(context).push<bool>(
        MaterialPageRoute(
          builder: (_) {
            if (produkProvider != null && widget.produkDao == null) {
              return MultiProvider(
                providers: [
                  ChangeNotifierProvider<PesananProvider>.value(
                    value: pesananProvider,
                  ),
                  ChangeNotifierProvider<ProdukProvider>.value(
                    value: produkProvider,
                  ),
                ],
                child: const PesananFormPage(),
              );
            }
            return ChangeNotifierProvider<PesananProvider>.value(
              value: pesananProvider,
              child: PesananFormPage(produkDao: widget.produkDao),
            );
          },
        ),
      );
    }

    if (created == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Pesanan berhasil dicatat.')),
      );
    }
  }

  Future<void> _openDetail(PesananDetail detail) async {
    final id = detail.pesanan.id;
    if (id == null) return;

    if (GoRouter.maybeOf(context) != null) {
      await context.push<bool>(AppRoutes.pesananDetail(id));
      return;
    }

    final pesananProvider = context.read<PesananProvider>();
    await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => ChangeNotifierProvider<PesananProvider>.value(
          value: pesananProvider,
          child: PesananDetailPage(pesananId: id),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<PesananProvider>();

    return Stack(
      children: [
        Column(
          children: [
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: Row(
                children: [
                  ChoiceChip(
                    label: const Text('Semua'),
                    selected: provider.selectedStatus == null,
                    onSelected: (_) => context
                        .read<PesananProvider>()
                        .loadPesanan(clearStatus: true),
                  ),
                  for (final status in StatusPesanan.values) ...[
                    const SizedBox(width: 8),
                    ChoiceChip(
                      label: Text(status.label),
                      selected: provider.selectedStatus == status,
                      onSelected: (_) => context
                          .read<PesananProvider>()
                          .loadPesanan(status: status),
                    ),
                  ],
                ],
              ),
            ),
            Expanded(child: _buildBody(provider)),
          ],
        ),
        Positioned(
          right: 16,
          bottom: 16,
          child: FloatingActionButton.extended(
            key: const Key('pesanan_add_fab'),
            heroTag: 'pesanan_add_fab',
            onPressed: _openCreateForm,
            icon: const Icon(Icons.add),
            label: const Text('Catat'),
          ),
        ),
      ],
    );
  }

  Widget _buildBody(PesananProvider provider) {
    if (provider.isLoading) {
      return const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(),
            SizedBox(height: 12),
            Text('Memuat daftar pesanan...'),
          ],
        ),
      );
    }

    if (provider.error != null) {
      return ErrorStateView(
        message: provider.error!,
        onRetry: () => context.read<PesananProvider>().loadPesanan(),
      );
    }

    if (provider.items.isEmpty) {
      if (provider.selectedStatus != null) {
        return EmptyStateView(
          icon: Icons.filter_list_off_outlined,
          title: 'Tidak ada pesanan ${provider.selectedStatus!.label}',
          description:
              'Belum ada pesanan dengan status ${provider.selectedStatus!.label}.',
          actionLabel: 'Tampilkan Semua',
          onAction: () =>
              context.read<PesananProvider>().loadPesanan(clearStatus: true),
        );
      }

      return const EmptyStateView(
        icon: Icons.receipt_long_outlined,
        title: 'Belum ada pesanan',
        description:
            'Catat pesanan marketplace untuk mengurangi stok otomatis dan memantau laba bersih.',
      );
    }

    return RefreshIndicator(
      onRefresh: () => context.read<PesananProvider>().loadPesanan(),
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 88),
        itemCount: provider.items.length,
        separatorBuilder: (_, _) => const SizedBox(height: 10),
        itemBuilder: (context, index) {
          final detail = provider.items[index];
          return _PesananCard(detail: detail, onTap: () => _openDetail(detail));
        },
      ),
    );
  }
}

class _PesananCard extends StatelessWidget {
  const _PesananCard({required this.detail, required this.onTap});

  final PesananDetail detail;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final pesanan = detail.pesanan;
    final ringkasan = detail.ringkasan;

    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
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
                      detail.namaProduk,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  StatusPesananBadge(status: pesanan.status),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                '${pesanan.marketplace} • ${pesanan.jumlah} unit • ${pesanan.tanggalPesan}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _MetricInfo(
                      label: 'Total Jual',
                      value: RupiahFormatter.format(ringkasan.totalJual),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _MetricInfo(
                      label: 'Laba Bersih',
                      value: RupiahFormatter.format(ringkasan.laba),
                      valueColor: ringkasan.laba < 0
                          ? colorScheme.error
                          : (pesanan.status == StatusPesanan.retur
                                ? colorScheme.onSurfaceVariant
                                : AppTheme.successColor),
                    ),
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

class _MetricInfo extends StatelessWidget {
  const _MetricInfo({
    required this.label,
    required this.value,
    this.valueColor,
  });

  final String label;
  final String value;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.bodyMedium?.copyWith(
            fontWeight: FontWeight.w600,
            color: valueColor ?? theme.colorScheme.onSurface,
          ),
        ),
      ],
    );
  }
}

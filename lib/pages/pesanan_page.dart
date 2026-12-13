import 'package:flutter/material.dart';

import '../database/pesanan_dao.dart';
import '../database/produk_dao.dart';
import '../models/pesanan.dart';
import '../theme/app_theme.dart';
import '../utils/rupiah_formatter.dart';
import '../widgets/state_views.dart';
import 'pesanan_detail_page.dart';
import 'pesanan_form_page.dart';

/// Page displaying the filterable list of orders and navigation to order form & detail.
class PesananPage extends StatefulWidget {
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
  State<PesananPage> createState() => _PesananPageState();
}

class _PesananPageState extends State<PesananPage> {
  late final PesananDao _pesananDao;
  late final ProdukDao _produkDao;

  List<PesananDetail> _pesananList = const [];
  StatusPesanan? _selectedStatus;
  bool _isLoading = true;
  String? _errorMessage;
  int _requestVersion = 0;

  @override
  void initState() {
    super.initState();
    _pesananDao = widget.pesananDao ?? PesananDao();
    _produkDao = widget.produkDao ?? ProdukDao();
    _loadPesanan();
  }

  @override
  void didUpdateWidget(covariant PesananPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refreshSignal != widget.refreshSignal) {
      _loadPesanan();
    }
  }

  Future<void> _loadPesanan({
    StatusPesanan? status,
    bool clearStatus = false,
  }) async {
    final activeStatus = clearStatus ? null : (status ?? _selectedStatus);
    final currentVersion = ++_requestVersion;

    setState(() {
      _selectedStatus = activeStatus;
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final results = await _pesananDao.getAllWithProduk(status: activeStatus);
      if (!mounted || currentVersion != _requestVersion) return;

      setState(() {
        _pesananList = results;
        _isLoading = false;
      });
    } catch (error) {
      if (!mounted || currentVersion != _requestVersion) return;

      setState(() {
        _isLoading = false;
        _errorMessage = 'Gagal memuat daftar pesanan: $error';
      });
    }
  }

  Future<void> _openCreateForm() async {
    final created = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) =>
            PesananFormPage(produkDao: _produkDao, pesananDao: _pesananDao),
      ),
    );

    if (created == true && mounted) {
      await _loadPesanan();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Pesanan berhasil dicatat.')),
      );
    }
  }

  Future<void> _openDetail(PesananDetail detail) async {
    final id = detail.pesanan.id;
    if (id == null) return;

    await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) =>
            PesananDetailPage(pesananId: id, pesananDao: _pesananDao),
      ),
    );

    if (mounted) {
      await _loadPesanan();
    }
  }

  @override
  Widget build(BuildContext context) {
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
                    selected: _selectedStatus == null,
                    onSelected: (_) => _loadPesanan(clearStatus: true),
                  ),
                  for (final status in StatusPesanan.values) ...[
                    const SizedBox(width: 8),
                    ChoiceChip(
                      label: Text(status.label),
                      selected: _selectedStatus == status,
                      onSelected: (_) => _loadPesanan(status: status),
                    ),
                  ],
                ],
              ),
            ),
            Expanded(child: _buildBody()),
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

  Widget _buildBody() {
    if (_isLoading) {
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

    if (_errorMessage != null) {
      return ErrorStateView(
        message: _errorMessage!,
        onRetry: () => _loadPesanan(),
      );
    }

    if (_pesananList.isEmpty) {
      if (_selectedStatus != null) {
        return EmptyStateView(
          icon: Icons.filter_list_off_outlined,
          title: 'Tidak ada pesanan ${_selectedStatus!.label}',
          description:
              'Belum ada pesanan dengan status ${_selectedStatus!.label}.',
          actionLabel: 'Tampilkan Semua',
          onAction: () => _loadPesanan(clearStatus: true),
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
      onRefresh: () => _loadPesanan(),
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 88),
        itemCount: _pesananList.length,
        separatorBuilder: (_, _) => const SizedBox(height: 10),
        itemBuilder: (context, index) {
          final detail = _pesananList[index];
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

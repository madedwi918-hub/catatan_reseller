import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../database/pesanan_dao.dart';
import '../models/pesanan.dart';
import '../providers/pesanan_provider.dart';
import '../services/business_rules.dart';
import '../services/pesanan_service.dart';
import '../theme/app_theme.dart';
import '../utils/rupiah_formatter.dart';
import '../widgets/state_views.dart';

/// Detail page displaying an order's immutable price snapshots, platform fee,
/// net profit, and allowed status transition actions with confirmation dialogs.
class PesananDetailPage extends StatelessWidget {
  const PesananDetailPage({
    super.key,
    required this.pesananId,
    this.pesananDao,
  });

  final int pesananId;
  final PesananDao? pesananDao;

  @override
  Widget build(BuildContext context) {
    final existingProvider = Provider.of<PesananProvider?>(
      context,
      listen: false,
    );
    final useExisting = existingProvider != null && pesananDao == null;

    if (useExisting) {
      return _PesananDetailContent(pesananId: pesananId);
    }

    return ChangeNotifierProvider<PesananProvider>(
      create: (_) =>
          PesananProvider(pesananService: PesananService(dao: pesananDao)),
      child: _PesananDetailContent(pesananId: pesananId),
    );
  }
}

class _PesananDetailContent extends StatefulWidget {
  const _PesananDetailContent({required this.pesananId});

  final int pesananId;

  @override
  State<_PesananDetailContent> createState() => _PesananDetailContentState();
}

class _PesananDetailContentState extends State<_PesananDetailContent> {
  PesananDetail? _detail;
  bool _isLoading = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _loadDetail();
  }

  @override
  void didUpdateWidget(covariant _PesananDetailContent oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.pesananId != widget.pesananId) {
      _loadDetail();
    }
  }

  Future<void> _loadDetail() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final detail = await context.read<PesananProvider>().getDetailById(
        widget.pesananId,
      );
      if (!mounted) return;
      setState(() {
        _detail = detail;
        _isLoading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _errorMessage = 'Gagal memuat detail pesanan: $error';
      });
    }
  }

  Future<void> _confirmAndUpdateStatus(
    PesananDetail detail,
    StatusPesanan targetStatus,
  ) async {
    final provider = context.read<PesananProvider>();
    if (provider.isSubmitting) return;

    final isRetur = targetStatus == StatusPesanan.retur;
    final pesanan = detail.pesanan;

    final String title = isRetur
        ? 'Konfirmasi Retur Pesanan'
        : 'Konfirmasi Ubah Status';
    final String content = switch (targetStatus) {
      StatusPesanan.dikirim =>
        'Ubah status pesanan "${detail.namaProduk}" menjadi Dikirim?',
      StatusPesanan.selesai =>
        'Tandai pesanan "${detail.namaProduk}" sebagai Selesai? Pesanan ini akan masuk ke laporan laba bulan penyelesaian.',
      StatusPesanan.retur =>
        'Yakin melakukan Retur untuk ${pesanan.jumlah} unit "${detail.namaProduk}"? Stok akan dikembalikan satu kali dan laba menjadi Rp0.',
      StatusPesanan.dikemas => '',
    };

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        final colorScheme = Theme.of(dialogContext).colorScheme;
        return AlertDialog(
          title: Text(title),
          content: Text(content),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Batal'),
            ),
            FilledButton(
              style: isRetur
                  ? FilledButton.styleFrom(
                      backgroundColor: colorScheme.error,
                      foregroundColor: colorScheme.onError,
                    )
                  : null,
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: Text(isRetur ? 'Ya, Retur' : 'Konfirmasi'),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !mounted) return;

    try {
      await provider.updateStatus(
        pesananId: widget.pesananId,
        statusBaru: targetStatus,
      );
      if (!mounted) return;

      await _loadDetail();
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isRetur
                ? 'Pesanan diretur. Stok berhasil dikembalikan.'
                : 'Status pesanan diubah menjadi ${targetStatus.label}.',
          ),
        ),
      );
    } on PesananException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(error.message),
          backgroundColor: Theme.of(context).colorScheme.error,
        ),
      );
      await _loadDetail();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal memperbarui status pesanan: $error'),
          backgroundColor: Theme.of(context).colorScheme.error,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isUpdatingStatus = context.select<PesananProvider, bool>(
      (provider) => provider.isSubmitting,
    );

    return Scaffold(
      appBar: AppBar(title: const Text('Detail Pesanan')),
      body: _buildBody(context, isUpdatingStatus),
    );
  }

  Widget _buildBody(BuildContext context, bool isUpdatingStatus) {
    if (_isLoading) {
      return const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(),
            SizedBox(height: 12),
            Text('Memuat detail pesanan...'),
          ],
        ),
      );
    }

    if (_errorMessage != null) {
      return ErrorStateView(message: _errorMessage!, onRetry: _loadDetail);
    }

    final detail = _detail;
    if (detail == null) {
      return const EmptyStateView(
        icon: Icons.receipt_long_outlined,
        title: 'Pesanan tidak ditemukan',
        description: 'Data pesanan yang diminta tidak tersedia.',
      );
    }

    final pesanan = detail.pesanan;
    final ringkasan = detail.ringkasan;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final feeLabel =
        'Biaya Platform (${BusinessRules.platformFeePercent}% + ${RupiahFormatter.format(BusinessRules.fixedPlatformFee)})';

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(
                          detail.namaProduk,
                          style: theme.textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      StatusPesananBadge(status: pesanan.status),
                    ],
                  ),
                  const SizedBox(height: 12),
                  _DetailRow(label: 'Marketplace', value: pesanan.marketplace),
                  const SizedBox(height: 6),
                  _DetailRow(label: 'Jumlah', value: '${pesanan.jumlah} unit'),
                  const SizedBox(height: 6),
                  _DetailRow(
                    label: 'Tanggal Pesan',
                    value: pesanan.tanggalPesan,
                  ),
                  const SizedBox(height: 6),
                  _DetailRow(
                    label: 'Tanggal Selesai',
                    value: pesanan.tanggalSelesai ?? '-',
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Snapshot Harga Satuan',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 10),
                  _DetailRow(
                    label: 'Harga Modal (Snapshot)',
                    value: RupiahFormatter.format(pesanan.hargaModalSnapshot),
                  ),
                  const SizedBox(height: 6),
                  _DetailRow(
                    label: 'Harga Jual (Snapshot)',
                    value: RupiahFormatter.format(pesanan.hargaJualSnapshot),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Rincian Biaya & Laba',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 10),
                  _DetailRow(
                    key: const Key('detail_total_jual'),
                    label: 'Total Harga Jual',
                    value: RupiahFormatter.format(ringkasan.totalJual),
                  ),
                  const SizedBox(height: 6),
                  _DetailRow(
                    key: const Key('detail_total_modal'),
                    label: 'Total Harga Modal',
                    value: RupiahFormatter.format(ringkasan.totalModal),
                  ),
                  const SizedBox(height: 6),
                  _DetailRow(
                    key: const Key('detail_biaya_platform'),
                    label: feeLabel,
                    value: RupiahFormatter.format(ringkasan.biayaPlatform),
                  ),
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 10),
                    child: Divider(),
                  ),
                  _DetailRow(
                    key: const Key('detail_laba_bersih'),
                    label: 'Laba Bersih',
                    value: RupiahFormatter.format(ringkasan.laba),
                    bold: true,
                    valueColor: ringkasan.laba < 0
                        ? colorScheme.error
                        : (pesanan.status == StatusPesanan.retur
                              ? colorScheme.onSurfaceVariant
                              : AppTheme.successColor),
                  ),
                  if (pesanan.status == StatusPesanan.retur) ...[
                    const SizedBox(height: 8),
                    Text(
                      'Pesanan berstatus Retur: laba bersih dihitung Rp0 dan tidak masuk laporan bulanan.',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ] else if (ringkasan.laba < 0) ...[
                    const SizedBox(height: 8),
                    Text(
                      'Laba bernilai negatif (rugi) dan ditampilkan apa adanya.',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colorScheme.error,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          _buildStatusActionsCard(context, detail, isUpdatingStatus),
        ],
      ),
    );
  }

  Widget _buildStatusActionsCard(
    BuildContext context,
    PesananDetail detail,
    bool isUpdatingStatus,
  ) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final nextStatuses = context.read<PesananProvider>().allowedNextStatuses(
      detail.pesanan.status,
    );

    return Card(
      key: const Key('pesanan_status_actions_card'),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Ubah Status Pesanan',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 10),
            if (nextStatuses.isEmpty)
              Text(
                'Status Retur bersifat final. Stok telah dikembalikan dan laba bernilai Rp0.',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              )
            else ...[
              for (final status in nextStatuses) ...[
                if (status == StatusPesanan.retur)
                  OutlinedButton.icon(
                    key: const Key('status_action_retur'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: colorScheme.error,
                      side: BorderSide(color: colorScheme.error),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                    onPressed: isUpdatingStatus
                        ? null
                        : () => _confirmAndUpdateStatus(detail, status),
                    icon: isUpdatingStatus
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.assignment_return_outlined),
                    label: Text(
                      isUpdatingStatus ? 'Memproses...' : 'Retur Pesanan',
                    ),
                  )
                else
                  FilledButton.icon(
                    key: Key('status_action_${status.name}'),
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                    onPressed: isUpdatingStatus
                        ? null
                        : () => _confirmAndUpdateStatus(detail, status),
                    icon: isUpdatingStatus
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : Icon(
                            status == StatusPesanan.dikirim
                                ? Icons.local_shipping_outlined
                                : Icons.check_circle_outline,
                          ),
                    label: Text(
                      isUpdatingStatus
                          ? 'Memproses...'
                          : (status == StatusPesanan.dikirim
                                ? 'Tandai Dikirim'
                                : 'Tandai Selesai'),
                    ),
                  ),
                if (status != nextStatuses.last) const SizedBox(height: 10),
              ],
            ],
          ],
        ),
      ),
    );
  }
}

/// Reusable semantic status chip for [StatusPesanan].
class StatusPesananBadge extends StatelessWidget {
  const StatusPesananBadge({super.key, required this.status});

  final StatusPesanan status;

  @override
  Widget build(BuildContext context) {
    final color = switch (status) {
      StatusPesanan.dikemas => const Color(0xFFD97706),
      StatusPesanan.dikirim => AppTheme.primaryColor,
      StatusPesanan.selesai => AppTheme.successColor,
      StatusPesanan.retur => AppTheme.errorColor,
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        status.label,
        style: Theme.of(context).textTheme.labelMedium?.copyWith(
          fontWeight: FontWeight.w600,
          color: color,
        ),
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({
    super.key,
    required this.label,
    required this.value,
    this.bold = false,
    this.valueColor,
  });

  final String label;
  final String value;
  final bool bold;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Text(
            label,
            style: bold
                ? theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  )
                : theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
          ),
        ),
        const SizedBox(width: 12),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: theme.textTheme.bodyMedium?.copyWith(
              fontWeight: bold ? FontWeight.w700 : FontWeight.w600,
              color: valueColor ?? theme.colorScheme.onSurface,
            ),
          ),
        ),
      ],
    );
  }
}

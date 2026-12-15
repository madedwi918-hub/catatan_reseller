import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../database/report_dao.dart';
import '../providers/laporan_provider.dart';
import '../services/report_service.dart';
import '../theme/app_theme.dart';
import '../utils/rupiah_formatter.dart';
import '../widgets/monthly_profit_chart.dart';
import '../widgets/state_views.dart';

/// Page displaying monthly net profit reports (`Selesai` orders only) and top-selling products.
class LaporanPage extends StatelessWidget {
  const LaporanPage({
    super.key,
    this.reportDao,
    this.initialMonth,
    this.refreshSignal = 0,
  });

  final ReportDao? reportDao;
  final DateTime? initialMonth;
  final int refreshSignal;

  @override
  Widget build(BuildContext context) {
    final existingProvider = Provider.of<LaporanProvider?>(
      context,
      listen: false,
    );
    final useExisting =
        existingProvider != null && reportDao == null && initialMonth == null;

    if (useExisting) {
      return _LaporanContent(refreshSignal: refreshSignal);
    }

    return ChangeNotifierProvider<LaporanProvider>(
      create: (_) => LaporanProvider(
        reportService: ReportService(dao: reportDao),
        initialMonth: initialMonth,
      )..loadLaporan(),
      child: _LaporanContent(refreshSignal: refreshSignal),
    );
  }
}

class _LaporanContent extends StatefulWidget {
  const _LaporanContent({required this.refreshSignal});

  final int refreshSignal;

  @override
  State<_LaporanContent> createState() => _LaporanContentState();
}

class _LaporanContentState extends State<_LaporanContent> {
  @override
  void didUpdateWidget(covariant _LaporanContent oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refreshSignal != widget.refreshSignal) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        context.read<LaporanProvider>().loadLaporan();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<LaporanProvider>();

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: Card(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              child: Row(
                children: [
                  IconButton(
                    key: const Key('laporan_prev_month'),
                    tooltip: 'Bulan sebelumnya',
                    onPressed: () =>
                        context.read<LaporanProvider>().changeMonth(-1),
                    icon: const Icon(Icons.chevron_left),
                  ),
                  Expanded(
                    child: Text(
                      provider.monthLabel,
                      key: const Key('laporan_month_label'),
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  IconButton(
                    key: const Key('laporan_next_month'),
                    tooltip: 'Bulan berikutnya',
                    onPressed: () =>
                        context.read<LaporanProvider>().changeMonth(1),
                    icon: const Icon(Icons.chevron_right),
                  ),
                ],
              ),
            ),
          ),
        ),
        Expanded(child: _buildBody(context, provider)),
      ],
    );
  }

  Widget _buildBody(BuildContext context, LaporanProvider provider) {
    if (provider.isLoading) {
      return const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(),
            SizedBox(height: 12),
            Text('Memuat laporan bulanan...'),
          ],
        ),
      );
    }

    if (provider.error != null) {
      return ErrorStateView(
        message: provider.error!,
        onRetry: () => context.read<LaporanProvider>().loadLaporan(),
      );
    }

    final laporan = provider.laporan;
    if (laporan == null) {
      return const SizedBox.shrink();
    }

    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final labaColor = laporan.labaBersih < 0
        ? colorScheme.error
        : (laporan.labaBersih > 0
              ? AppTheme.successColor
              : colorScheme.onSurface);

    return RefreshIndicator(
      onRefresh: () => context.read<LaporanProvider>().loadLaporan(),
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Card(
              key: const Key('laporan_ringkasan_card'),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Laba Bersih (Pesanan Selesai)',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      RupiahFormatter.format(laporan.labaBersih),
                      key: const Key('laporan_laba_bersih_value'),
                      style: theme.textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: labaColor,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${laporan.jumlahPesananSelesai} pesanan selesai • ${laporan.totalUnitTerjual} unit terjual',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 12),
                      child: Divider(),
                    ),
                    _ReportRow(
                      label: 'Total Harga Jual',
                      value: RupiahFormatter.format(laporan.totalJual),
                    ),
                    const SizedBox(height: 6),
                    _ReportRow(
                      label: 'Total Harga Modal',
                      value: RupiahFormatter.format(laporan.totalModal),
                    ),
                    const SizedBox(height: 6),
                    _ReportRow(
                      label: 'Total Biaya Platform',
                      value: RupiahFormatter.format(laporan.totalBiayaPlatform),
                    ),
                  ],
                ),
              ),
            ),
            if (provider.trenLaba.isNotEmpty) ...[
              const SizedBox(height: 12),
              MonthlyProfitChart(
                points: provider.trenLaba,
                selectedMonthKey: provider.monthKey,
                onSelectMonth: (key) =>
                    context.read<LaporanProvider>().selectMonthKey(key),
              ),
            ],
            const SizedBox(height: 16),
            Text(
              'Produk Terlaris (Unit Terjual)',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 8),
            if (laporan.produkTerlaris.isEmpty)
              Card(
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 28,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      CircleAvatar(
                        radius: 26,
                        backgroundColor: colorScheme.primary.withValues(
                          alpha: 0.12,
                        ),
                        child: Icon(
                          Icons.bar_chart_outlined,
                          color: colorScheme.primary,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'Belum ada penjualan selesai',
                        textAlign: TextAlign.center,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Tidak ada pesanan berstatus Selesai pada bulan ${provider.monthLabel}.',
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              )
            else
              for (var i = 0; i < laporan.produkTerlaris.length; i++) ...[
                _ProdukTerlarisTile(
                  rank: i + 1,
                  item: laporan.produkTerlaris[i],
                ),
                if (i < laporan.produkTerlaris.length - 1)
                  const SizedBox(height: 8),
              ],
          ],
        ),
      ),
    );
  }
}

class _ProdukTerlarisTile extends StatelessWidget {
  const _ProdukTerlarisTile({required this.rank, required this.item});

  final int rank;
  final ProdukTerlaris item;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Card(
      key: Key('laporan_terlaris_rank_$rank'),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            CircleAvatar(
              radius: 18,
              backgroundColor: colorScheme.primary.withValues(alpha: 0.12),
              child: Text(
                '#$rank',
                style: theme.textTheme.labelMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: colorScheme.primary,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.namaProduk,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${item.jumlahPesanan} pesanan selesai',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: colorScheme.primary.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                '${item.totalUnitTerjual} unit',
                style: theme.textTheme.labelMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: colorScheme.primary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ReportRow extends StatelessWidget {
  const _ReportRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Text(
            label,
            style: theme.textTheme.bodyMedium?.copyWith(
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
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }
}

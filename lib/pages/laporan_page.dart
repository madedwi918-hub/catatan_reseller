import 'package:flutter/material.dart';

import '../database/report_dao.dart';
import '../theme/app_theme.dart';
import '../utils/date_formatter.dart';
import '../utils/rupiah_formatter.dart';
import '../widgets/monthly_profit_chart.dart';
import '../widgets/state_views.dart';

/// Page displaying monthly net profit reports (`Selesai` orders only) and top-selling products.
class LaporanPage extends StatefulWidget {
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
  State<LaporanPage> createState() => _LaporanPageState();
}

class _LaporanPageState extends State<LaporanPage> {
  static const List<String> _monthNamesId = [
    'Januari',
    'Februari',
    'Maret',
    'April',
    'Mei',
    'Juni',
    'Juli',
    'Agustus',
    'September',
    'Oktober',
    'November',
    'Desember',
  ];

  late final ReportDao _reportDao;
  late DateTime _selectedMonth;

  LaporanBulanan? _laporan;
  List<LabaBulananPoint> _trenLaba = const [];
  bool _isLoading = true;
  String? _errorMessage;
  int _requestVersion = 0;

  @override
  void initState() {
    super.initState();
    _reportDao = widget.reportDao ?? ReportDao();
    final base = widget.initialMonth ?? DateTime.now();
    _selectedMonth = DateTime(base.year, base.month);
    _loadLaporan();
  }

  @override
  void didUpdateWidget(covariant LaporanPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refreshSignal != widget.refreshSignal) {
      _loadLaporan();
    }
  }

  String get _monthKey => DateFormatter.formatMonthKey(_selectedMonth);

  String get _monthLabel =>
      '${_monthNamesId[_selectedMonth.month - 1]} ${_selectedMonth.year}';

  Future<void> _loadLaporan() async {
    final currentVersion = ++_requestVersion;
    final key = _monthKey;

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final result = await _reportDao.getLaporanBulanan(key);
      final tren = await _reportDao.getTrenLabaBulanan(
        anchorMonth: _selectedMonth,
        jumlahBulan: 6,
      );
      if (!mounted || currentVersion != _requestVersion) return;

      setState(() {
        _laporan = result;
        _trenLaba = tren;
        _isLoading = false;
      });
    } catch (error) {
      if (!mounted || currentVersion != _requestVersion) return;

      setState(() {
        _isLoading = false;
        _errorMessage = 'Gagal memuat laporan bulanan: $error';
      });
    }
  }

  void _changeMonth(int deltaMonths) {
    setState(() {
      _selectedMonth = DateTime(
        _selectedMonth.year,
        _selectedMonth.month + deltaMonths,
      );
    });
    _loadLaporan();
  }

  void _selectMonthKey(String yearMonth) {
    final parts = yearMonth.split('-');
    if (parts.length != 2) return;
    final year = int.tryParse(parts[0]);
    final month = int.tryParse(parts[1]);
    if (year == null || month == null) return;
    setState(() {
      _selectedMonth = DateTime(year, month);
    });
    _loadLaporan();
  }

  @override
  Widget build(BuildContext context) {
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
                    onPressed: () => _changeMonth(-1),
                    icon: const Icon(Icons.chevron_left),
                  ),
                  Expanded(
                    child: Text(
                      _monthLabel,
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
                    onPressed: () => _changeMonth(1),
                    icon: const Icon(Icons.chevron_right),
                  ),
                ],
              ),
            ),
          ),
        ),
        Expanded(child: _buildBody(context)),
      ],
    );
  }

  Widget _buildBody(BuildContext context) {
    if (_isLoading) {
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

    if (_errorMessage != null) {
      return ErrorStateView(message: _errorMessage!, onRetry: _loadLaporan);
    }

    final laporan = _laporan;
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
      onRefresh: _loadLaporan,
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
            if (_trenLaba.isNotEmpty) ...[
              const SizedBox(height: 12),
              MonthlyProfitChart(
                points: _trenLaba,
                selectedMonthKey: _monthKey,
                onSelectMonth: _selectMonthKey,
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
                        'Tidak ada pesanan berstatus Selesai pada bulan $_monthLabel.',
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

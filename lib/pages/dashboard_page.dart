import 'package:flutter/material.dart';

import '../database/report_dao.dart';
import '../theme/app_theme.dart';
import '../utils/date_formatter.dart';
import '../utils/rupiah_formatter.dart';
import '../widgets/state_views.dart';

/// Dashboard tab showing real-time stock, active orders, and current-month net profit.
class DashboardPage extends StatefulWidget {
  const DashboardPage({
    super.key,
    this.reportDao,
    this.currentMonth,
    this.refreshSignal = 0,
    this.onNavigateTab,
  });

  final ReportDao? reportDao;
  final DateTime? currentMonth;
  final int refreshSignal;
  final ValueChanged<int>? onNavigateTab;

  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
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

  RingkasanDashboard? _ringkasan;
  bool _isLoading = true;
  String? _errorMessage;
  int _requestVersion = 0;

  @override
  void initState() {
    super.initState();
    _reportDao = widget.reportDao ?? ReportDao();
    _loadDashboard();
  }

  @override
  void didUpdateWidget(covariant DashboardPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refreshSignal != widget.refreshSignal) {
      _loadDashboard();
    }
  }

  DateTime get _activeMonthDate {
    final base = widget.currentMonth ?? DateTime.now();
    return DateTime(base.year, base.month);
  }

  String get _monthLabel {
    final date = _activeMonthDate;
    return '${_monthNamesId[date.month - 1]} ${date.year}';
  }

  Future<void> _loadDashboard() async {
    final currentVersion = ++_requestVersion;
    final monthKey = DateFormatter.formatMonthKey(_activeMonthDate);

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final result = await _reportDao.getRingkasanDashboard(
        yearMonth: monthKey,
      );
      if (!mounted || currentVersion != _requestVersion) return;

      setState(() {
        _ringkasan = result;
        _isLoading = false;
      });
    } catch (error) {
      if (!mounted || currentVersion != _requestVersion) return;

      setState(() {
        _isLoading = false;
        _errorMessage = 'Gagal memuat ringkasan dashboard: $error';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(),
            SizedBox(height: 12),
            Text('Memuat ringkasan dashboard...'),
          ],
        ),
      );
    }

    if (_errorMessage != null) {
      return ErrorStateView(message: _errorMessage!, onRetry: _loadDashboard);
    }

    final data = _ringkasan;
    if (data == null) {
      return const SizedBox.shrink();
    }

    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final labaColor = data.labaBulanIni < 0
        ? colorScheme.error
        : (data.labaBulanIni > 0
              ? AppTheme.successColor
              : colorScheme.onSurface);
    final isEmptyAll =
        data.jumlahProduk == 0 &&
        data.pesananAktif == 0 &&
        data.jumlahPesananSelesaiBulanIni == 0;

    return RefreshIndicator(
      onRefresh: _loadDashboard,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            key: const Key('dashboard_laba_card'),
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: widget.onNavigateTab == null
                  ? null
                  : () => widget.onNavigateTab!(3),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        CircleAvatar(
                          radius: 20,
                          backgroundColor: colorScheme.primary.withValues(
                            alpha: 0.12,
                          ),
                          child: Icon(
                            Icons.account_balance_wallet_outlined,
                            color: colorScheme.primary,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Laba Bersih Bulan Ini',
                                style: theme.textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              Text(
                                _monthLabel,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Text(
                      RupiahFormatter.format(data.labaBulanIni),
                      key: const Key('dashboard_laba_value'),
                      style: theme.textTheme.headlineMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: labaColor,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${data.jumlahPesananSelesaiBulanIni} pesanan selesai pada $_monthLabel',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          _SummaryMetricCard(
            cardKey: const Key('dashboard_stok_card'),
            valueKey: const Key('dashboard_stok_value'),
            icon: Icons.inventory_2_outlined,
            iconColor: colorScheme.primary,
            title: 'Stok Tersedia',
            value: '${data.totalStokTersedia} unit',
            subtitle: 'Dari ${data.jumlahProduk} produk terdaftar',
            onTap: widget.onNavigateTab == null
                ? null
                : () => widget.onNavigateTab!(1),
          ),
          const SizedBox(height: 12),
          _SummaryMetricCard(
            cardKey: const Key('dashboard_pesanan_aktif_card'),
            valueKey: const Key('dashboard_pesanan_aktif_value'),
            icon: Icons.local_shipping_outlined,
            iconColor: const Color(0xFFD97706),
            title: 'Pesanan Aktif',
            value: '${data.pesananAktif} pesanan',
            subtitle:
                '${data.pesananDikemas} dikemas • ${data.pesananDikirim} dikirim',
            onTap: widget.onNavigateTab == null
                ? null
                : () => widget.onNavigateTab!(2),
          ),
          if (isEmptyAll) ...[
            const SizedBox(height: 16),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.info_outline, color: colorScheme.primary),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Belum ada data produk atau transaksi. Tambahkan produk di tab Produk lalu catat pesanan di tab Pesanan.',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _SummaryMetricCard extends StatelessWidget {
  const _SummaryMetricCard({
    required this.cardKey,
    required this.valueKey,
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.value,
    required this.subtitle,
    this.onTap,
  });

  final Key cardKey;
  final Key valueKey;
  final IconData icon;
  final Color iconColor;
  final String title;
  final String value;
  final String subtitle;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Card(
      key: cardKey,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              CircleAvatar(
                radius: 22,
                backgroundColor: iconColor.withValues(alpha: 0.12),
                child: Icon(icon, color: iconColor),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      value,
                      key: valueKey,
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              if (onTap != null)
                Icon(Icons.chevron_right, color: colorScheme.onSurfaceVariant),
            ],
          ),
        ),
      ),
    );
  }
}

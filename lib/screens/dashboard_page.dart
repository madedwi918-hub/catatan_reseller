import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../database/report_dao.dart';
import '../providers/dashboard_provider.dart';
import '../router/app_router.dart';
import '../services/report_service.dart';
import '../theme/app_theme.dart';
import '../utils/rupiah_formatter.dart';
import '../widgets/state_views.dart';

/// Dashboard tab showing real-time stock, active orders, and current-month net profit.
class DashboardPage extends StatelessWidget {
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
  Widget build(BuildContext context) {
    final existingProvider = Provider.of<DashboardProvider?>(
      context,
      listen: false,
    );
    final useExisting =
        existingProvider != null && reportDao == null && currentMonth == null;

    if (useExisting) {
      return _DashboardContent(
        refreshSignal: refreshSignal,
        onNavigateTab: onNavigateTab,
      );
    }

    return ChangeNotifierProvider<DashboardProvider>(
      create: (_) => DashboardProvider(
        reportService: ReportService(dao: reportDao),
        currentMonth: currentMonth,
      )..loadDashboard(),
      child: _DashboardContent(
        refreshSignal: refreshSignal,
        onNavigateTab: onNavigateTab,
      ),
    );
  }
}

class _DashboardContent extends StatefulWidget {
  const _DashboardContent({required this.refreshSignal, this.onNavigateTab});

  final int refreshSignal;
  final ValueChanged<int>? onNavigateTab;

  @override
  State<_DashboardContent> createState() => _DashboardContentState();
}

class _DashboardContentState extends State<_DashboardContent> {
  @override
  void didUpdateWidget(covariant _DashboardContent oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refreshSignal != widget.refreshSignal) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        context.read<DashboardProvider>().loadDashboard();
      });
    }
  }

  VoidCallback? _navigateToTab(BuildContext context, int index) {
    if (widget.onNavigateTab != null) {
      return () => widget.onNavigateTab!(index);
    }
    if (GoRouter.maybeOf(context) != null) {
      return () => context.go(AppRoutes.tabPaths[index]);
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<DashboardProvider>();

    if (provider.isLoading) {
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

    if (provider.error != null) {
      return ErrorStateView(
        message: provider.error!,
        onRetry: () => context.read<DashboardProvider>().loadDashboard(),
      );
    }

    final data = provider.ringkasan;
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
      onRefresh: () => context.read<DashboardProvider>().loadDashboard(),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            key: const Key('dashboard_laba_card'),
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: _navigateToTab(context, 3),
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
                                provider.monthLabel,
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
                      '${data.jumlahPesananSelesaiBulanIni} pesanan selesai pada ${provider.monthLabel}',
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
            onTap: _navigateToTab(context, 1),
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
            onTap: _navigateToTab(context, 2),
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

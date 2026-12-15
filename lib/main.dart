import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'providers/dashboard_provider.dart';
import 'providers/laporan_provider.dart';
import 'providers/pesanan_provider.dart';
import 'providers/produk_provider.dart';
import 'screens/main_navigation_page.dart';
import 'services/pesanan_service.dart';
import 'services/produk_service.dart';
import 'services/report_service.dart';
import 'theme/app_theme.dart';

void main() {
  runApp(const CatatanResellerApp());
}

/// Root widget for the Catatan Reseller application with centralized MultiProvider.
class CatatanResellerApp extends StatelessWidget {
  const CatatanResellerApp({super.key});

  @override
  Widget build(BuildContext context) {
    final produkService = ProdukService();
    final pesananService = PesananService();
    final reportService = ReportService();

    return MultiProvider(
      providers: [
        ChangeNotifierProvider<DashboardProvider>(
          create: (_) =>
              DashboardProvider(reportService: reportService)..loadDashboard(),
        ),
        ChangeNotifierProvider<LaporanProvider>(
          create: (_) =>
              LaporanProvider(reportService: reportService)..loadLaporan(),
        ),
        ChangeNotifierProvider<ProdukProvider>(
          create: (context) => ProdukProvider(
            produkService: produkService,
            onDataChanged: () async {
              await context.read<DashboardProvider>().loadDashboard();
            },
          )..loadProduk(),
        ),
        ChangeNotifierProvider<PesananProvider>(
          create: (context) => PesananProvider(
            pesananService: pesananService,
            onDataChanged: () async {
              await Future.wait([
                context.read<ProdukProvider>().loadProduk(),
                context.read<DashboardProvider>().loadDashboard(),
                context.read<LaporanProvider>().loadLaporan(),
              ]);
            },
          )..loadPesanan(),
        ),
      ],
      child: MaterialApp(
        title: 'Catatan Reseller',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.lightTheme,
        home: const MainNavigationPage(),
      ),
    );
  }
}

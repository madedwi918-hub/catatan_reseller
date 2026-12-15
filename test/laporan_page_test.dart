import 'package:catatan_reseller/database/database_helper.dart';
import 'package:catatan_reseller/database/pesanan_dao.dart';
import 'package:catatan_reseller/database/produk_dao.dart';
import 'package:catatan_reseller/database/report_dao.dart';
import 'package:catatan_reseller/models/pesanan.dart';
import 'package:catatan_reseller/models/produk.dart';
import 'package:catatan_reseller/screens/laporan_page.dart';
import 'package:catatan_reseller/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

Widget _wrapPage(Widget child) {
  return MaterialApp(
    theme: AppTheme.lightTheme,
    home: Scaffold(body: child),
  );
}

void main() {
  late ProdukDao produkDao;
  late PesananDao pesananDao;
  late ReportDao reportDao;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfiNoIsolate;
  });

  setUp(() async {
    await DatabaseHelper.instance.resetForTest(
      databasePath: inMemoryDatabasePath,
    );
    produkDao = ProdukDao();
    pesananDao = PesananDao();
    reportDao = ReportDao();
  });

  tearDown(() async {
    await DatabaseHelper.instance.resetForTest();
  });

  group('LaporanPage R2', () {
    testWidgets('shows Rp0 and empty state when selected month has no data', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrapPage(
          LaporanPage(reportDao: reportDao, initialMonth: DateTime(2026, 12)),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Desember 2026'), findsOneWidget);
      final labaText = tester.widget<Text>(
        find.byKey(const Key('laporan_laba_bersih_value')),
      );
      expect(labaText.data, 'Rp0');
      expect(find.text('Belum ada penjualan selesai'), findsOneWidget);
    });

    testWidgets(
      'displays net profit and top-selling ranking, and switches months with picker',
      (tester) async {
        final p1 = await produkDao.insert(
          const Produk(
            nama: 'Jaket Bomber',
            hargaModal: 30000,
            hargaJual: 50000,
            stok: 10,
          ),
        );
        final p2 = await produkDao.insert(
          const Produk(
            nama: 'Kaos Polos',
            hargaModal: 70000,
            hargaJual: 100000,
            stok: 10,
          ),
        );

        // Dec 2026: 3 x 50000 (modal 30000) -> laba 51500
        final oDec = await pesananDao.createPesanan(
          produkId: p1,
          jumlah: 3,
          marketplace: 'Shopee',
          tanggalPesan: '2026-12-01',
        );
        await pesananDao.updateStatus(
          pesananId: oDec,
          statusBaru: StatusPesanan.dikirim,
        );
        await pesananDao.updateStatus(
          pesananId: oDec,
          statusBaru: StatusPesanan.selesai,
          tanggalSelesai: '2026-12-05',
        );

        // Nov 2026: 1 x 100000 (modal 70000) -> laba 24000
        final oNov = await pesananDao.createPesanan(
          produkId: p2,
          jumlah: 1,
          marketplace: 'Tokopedia',
          tanggalPesan: '2026-11-10',
        );
        await pesananDao.updateStatus(
          pesananId: oNov,
          statusBaru: StatusPesanan.dikirim,
        );
        await pesananDao.updateStatus(
          pesananId: oNov,
          statusBaru: StatusPesanan.selesai,
          tanggalSelesai: '2026-11-12',
        );

        await tester.pumpWidget(
          _wrapPage(
            LaporanPage(reportDao: reportDao, initialMonth: DateTime(2026, 12)),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Desember 2026'), findsOneWidget);
        expect(find.text('Rp51.500'), findsOneWidget);
        expect(find.text('Jaket Bomber'), findsOneWidget);
        expect(find.text('3 unit'), findsOneWidget);

        // Go to November 2026.
        await tester.tap(find.byKey(const Key('laporan_prev_month')));
        await tester.pumpAndSettle();

        expect(find.text('November 2026'), findsOneWidget);
        expect(find.text('Rp24.000'), findsOneWidget);
        expect(find.text('Kaos Polos'), findsOneWidget);
        expect(find.text('1 unit'), findsOneWidget);

        // Go to October 2026 (no data -> Rp0 and empty state).
        await tester.tap(find.byKey(const Key('laporan_prev_month')));
        await tester.pumpAndSettle();

        expect(find.text('Oktober 2026'), findsOneWidget);
        expect(find.text('Belum ada penjualan selesai'), findsOneWidget);
      },
    );

    testWidgets('renders without overflow on compact viewport', (tester) async {
      tester.view.physicalSize = const Size(320, 480);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final p1 = await produkDao.insert(
        const Produk(
          nama: 'Sepatu Olahraga Running Ultralight Edisi Khusus 2026',
          hargaModal: 100000,
          hargaJual: 200000,
          stok: 10,
        ),
      );
      final o1 = await pesananDao.createPesanan(
        produkId: p1,
        jumlah: 4,
        marketplace: 'Shopee',
        tanggalPesan: '2026-12-01',
      );
      await pesananDao.updateStatus(
        pesananId: o1,
        statusBaru: StatusPesanan.dikirim,
      );
      await pesananDao.updateStatus(
        pesananId: o1,
        statusBaru: StatusPesanan.selesai,
        tanggalSelesai: '2026-12-05',
      );

      await tester.pumpWidget(
        _wrapPage(
          LaporanPage(reportDao: reportDao, initialMonth: DateTime(2026, 12)),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      await tester.scrollUntilVisible(find.text('4 unit'), 120);
      expect(tester.takeException(), isNull);
      expect(find.text('4 unit'), findsOneWidget);
    });

    testWidgets(
      'B1: renders MonthlyProfitChart with positive, zero, and negative bars and allows tapping a bar',
      (tester) async {
        final pUntung = await produkDao.insert(
          const Produk(
            nama: 'Jaket Untung',
            hargaModal: 70000,
            hargaJual: 100000,
            stok: 10,
          ),
        );
        final pRugi = await produkDao.insert(
          const Produk(
            nama: 'Aksesoris Rugi',
            hargaModal: 10000,
            hargaJual: 10000,
            stok: 10,
          ),
        );

        // Dec 2026: +24000
        final oDec = await pesananDao.createPesanan(
          produkId: pUntung,
          jumlah: 1,
          marketplace: 'Shopee',
          tanggalPesan: '2026-12-01',
        );
        await pesananDao.updateStatus(
          pesananId: oDec,
          statusBaru: StatusPesanan.dikirim,
        );
        await pesananDao.updateStatus(
          pesananId: oDec,
          statusBaru: StatusPesanan.selesai,
          tanggalSelesai: '2026-12-05',
        );

        // Nov 2026: -1500
        final oNov = await pesananDao.createPesanan(
          produkId: pRugi,
          jumlah: 1,
          marketplace: 'Tokopedia',
          tanggalPesan: '2026-11-01',
        );
        await pesananDao.updateStatus(
          pesananId: oNov,
          statusBaru: StatusPesanan.dikirim,
        );
        await pesananDao.updateStatus(
          pesananId: oNov,
          statusBaru: StatusPesanan.selesai,
          tanggalSelesai: '2026-11-05',
        );

        await tester.pumpWidget(
          _wrapPage(
            LaporanPage(reportDao: reportDao, initialMonth: DateTime(2026, 12)),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('laporan_profit_chart')), findsOneWidget);
        expect(find.byKey(const Key('chart_bar_2026-12')), findsOneWidget);
        expect(find.byKey(const Key('chart_bar_2026-11')), findsOneWidget);
        expect(find.byKey(const Key('chart_bar_2026-10')), findsOneWidget);

        // Tap November bar -> switches selected month and displays -Rp1.500.
        await tester.tap(find.byKey(const Key('chart_bar_2026-11')));
        await tester.pumpAndSettle();

        expect(find.text('November 2026'), findsOneWidget);
        expect(
          tester
              .widget<Text>(find.byKey(const Key('laporan_laba_bersih_value')))
              .data,
          '-Rp1.500',
        );
      },
    );
  });
}

import 'package:catatan_reseller/database/database_helper.dart';
import 'package:catatan_reseller/database/pesanan_dao.dart';
import 'package:catatan_reseller/database/produk_dao.dart';
import 'package:catatan_reseller/database/report_dao.dart';
import 'package:catatan_reseller/main.dart';
import 'package:catatan_reseller/models/pesanan.dart';
import 'package:catatan_reseller/models/produk.dart';
import 'package:catatan_reseller/screens/dashboard_page.dart';
import 'package:catatan_reseller/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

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

  group('Dashboard R3', () {
    test(
      'ReportDao.getRingkasanDashboard updates across product, order, completion, and retur',
      () async {
        final empty = await reportDao.getRingkasanDashboard(
          yearMonth: '2026-12',
        );
        expect(empty.totalStokTersedia, 0);
        expect(empty.pesananAktif, 0);
        expect(empty.labaBulanIni, 0);

        final produkId = await produkDao.insert(
          const Produk(
            nama: 'Jaket Parka',
            hargaModal: 30000,
            hargaJual: 50000,
            stok: 5,
          ),
        );

        final afterProduk = await reportDao.getRingkasanDashboard(
          yearMonth: '2026-12',
        );
        expect(afterProduk.totalStokTersedia, 5);
        expect(afterProduk.jumlahProduk, 1);

        final pesananId = await pesananDao.createPesanan(
          produkId: produkId,
          jumlah: 3,
          marketplace: 'Shopee',
          tanggalPesan: '2026-12-01',
        );

        final afterOrder = await reportDao.getRingkasanDashboard(
          yearMonth: '2026-12',
        );
        expect(afterOrder.totalStokTersedia, 2);
        expect(afterOrder.pesananAktif, 1);
        expect(afterOrder.pesananDikemas, 1);
        expect(afterOrder.pesananDikirim, 0);
        expect(afterOrder.labaBulanIni, 0);

        await pesananDao.updateStatus(
          pesananId: pesananId,
          statusBaru: StatusPesanan.dikirim,
        );
        final afterDikirim = await reportDao.getRingkasanDashboard(
          yearMonth: '2026-12',
        );
        expect(afterDikirim.pesananAktif, 1);
        expect(afterDikirim.pesananDikemas, 0);
        expect(afterDikirim.pesananDikirim, 1);
        expect(afterDikirim.labaBulanIni, 0);

        await pesananDao.updateStatus(
          pesananId: pesananId,
          statusBaru: StatusPesanan.selesai,
          tanggalSelesai: '2026-12-10',
        );
        final afterSelesai = await reportDao.getRingkasanDashboard(
          yearMonth: '2026-12',
        );
        expect(afterSelesai.totalStokTersedia, 2);
        expect(afterSelesai.pesananAktif, 0);
        expect(afterSelesai.labaBulanIni, 51500);

        await pesananDao.updateStatus(
          pesananId: pesananId,
          statusBaru: StatusPesanan.retur,
        );
        final afterRetur = await reportDao.getRingkasanDashboard(
          yearMonth: '2026-12',
        );
        expect(afterRetur.totalStokTersedia, 5);
        expect(afterRetur.pesananAktif, 0);
        expect(afterRetur.labaBulanIni, 0);
      },
    );

    testWidgets(
      'DashboardPage refreshes automatically when refreshSignal changes after transactions and retur',
      (tester) async {
        Future<void> pumpDashboard(int signal) async {
          await tester.pumpWidget(
            MaterialApp(
              theme: AppTheme.lightTheme,
              home: Scaffold(
                body: DashboardPage(
                  reportDao: reportDao,
                  currentMonth: DateTime(2026, 12),
                  refreshSignal: signal,
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
        }

        await pumpDashboard(0);
        expect(
          tester
              .widget<Text>(find.byKey(const Key('dashboard_laba_value')))
              .data,
          'Rp0',
        );
        expect(
          tester
              .widget<Text>(find.byKey(const Key('dashboard_stok_value')))
              .data,
          '0 unit',
        );
        expect(
          tester
              .widget<Text>(
                find.byKey(const Key('dashboard_pesanan_aktif_value')),
              )
              .data,
          '0 pesanan',
        );

        final produkId = await produkDao.insert(
          const Produk(
            nama: 'Kaos Polos',
            hargaModal: 70000,
            hargaJual: 100000,
            stok: 5,
          ),
        );
        final orderId = await pesananDao.createPesanan(
          produkId: produkId,
          jumlah: 1,
          marketplace: 'Shopee',
          tanggalPesan: '2026-12-02',
        );

        await pumpDashboard(1);
        expect(
          tester
              .widget<Text>(find.byKey(const Key('dashboard_stok_value')))
              .data,
          '4 unit',
        );
        expect(
          tester
              .widget<Text>(
                find.byKey(const Key('dashboard_pesanan_aktif_value')),
              )
              .data,
          '1 pesanan',
        );

        await pesananDao.updateStatus(
          pesananId: orderId,
          statusBaru: StatusPesanan.dikirim,
        );
        await pesananDao.updateStatus(
          pesananId: orderId,
          statusBaru: StatusPesanan.selesai,
          tanggalSelesai: '2026-12-03',
        );

        await pumpDashboard(2);
        expect(
          tester
              .widget<Text>(find.byKey(const Key('dashboard_laba_value')))
              .data,
          'Rp24.000',
        );
        expect(
          tester
              .widget<Text>(
                find.byKey(const Key('dashboard_pesanan_aktif_value')),
              )
              .data,
          '0 pesanan',
        );

        await pesananDao.updateStatus(
          pesananId: orderId,
          statusBaru: StatusPesanan.retur,
        );

        await pumpDashboard(3);
        expect(
          tester
              .widget<Text>(find.byKey(const Key('dashboard_laba_value')))
              .data,
          'Rp0',
        );
        expect(
          tester
              .widget<Text>(find.byKey(const Key('dashboard_stok_value')))
              .data,
          '5 unit',
        );
      },
    );

    testWidgets(
      'MainNavigationPage refreshes Dashboard when switching back from Produk tab',
      (tester) async {
        await tester.pumpWidget(const CatatanResellerApp());
        await tester.pumpAndSettle();

        expect(
          tester
              .widget<Text>(find.byKey(const Key('dashboard_stok_value')))
              .data,
          '0 unit',
        );

        // Switch to Produk tab and add a product.
        await tester.tap(
          find.descendant(
            of: find.byType(NavigationBar),
            matching: find.text('Produk'),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('produk_add_fab')));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const Key('produk_nama_field')),
          'Totebag',
        );
        await tester.enterText(
          find.byKey(const Key('produk_harga_modal_field')),
          '20000',
        );
        await tester.enterText(
          find.byKey(const Key('produk_harga_jual_field')),
          '45000',
        );
        await tester.enterText(find.byKey(const Key('produk_stok_field')), '7');
        await tester.tap(find.byKey(const Key('produk_submit_button')));
        await tester.pumpAndSettle();

        // Switch back to Dashboard tab -> must refresh automatically.
        await tester.tap(
          find.descendant(
            of: find.byType(NavigationBar),
            matching: find.text('Dashboard'),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          tester
              .widget<Text>(find.byKey(const Key('dashboard_stok_value')))
              .data,
          '7 unit',
        );
      },
    );

    testWidgets('renders without overflow on compact viewport', (tester) async {
      tester.view.physicalSize = const Size(320, 480);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: Scaffold(
            body: DashboardPage(
              reportDao: reportDao,
              currentMonth: DateTime(2026, 12),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('Laba Bersih Bulan Ini'), findsOneWidget);
    });
  });
}

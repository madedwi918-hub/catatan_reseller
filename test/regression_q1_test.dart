import 'dart:io';

import 'package:catatan_reseller/database/database_helper.dart';
import 'package:catatan_reseller/database/pesanan_dao.dart';
import 'package:catatan_reseller/database/produk_dao.dart';
import 'package:catatan_reseller/database/report_dao.dart';
import 'package:catatan_reseller/main.dart';
import 'package:catatan_reseller/models/pesanan.dart';
import 'package:catatan_reseller/models/produk.dart';
import 'package:catatan_reseller/utils/date_formatter.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfiNoIsolate;
  });

  tearDown(() async {
    await DatabaseHelper.instance.resetForTest();
  });

  test(
    'Q1 persistence regression: full workflow survives file-backed DB close and reopen',
    () async {
      final tempDir = await Directory.systemTemp.createTemp(
        'catatan_reseller_q1_',
      );
      final dbPath = p.join(tempDir.path, 'q1_persistence.db');

      try {
        await DatabaseHelper.instance.resetForTest(databasePath: dbPath);

        final produkDao = ProdukDao();
        final pesananDao = PesananDao();
        final reportDao = ReportDao();
        final today = DateFormatter.todayIsoDate();
        final currentMonthKey = DateFormatter.formatMonthKey(DateTime.now());

        // 1. Add product (modal 30000, jual 50000, stok 5) and order 3 units -> stok 2.
        final produkId = await produkDao.insert(
          const Produk(
            nama: 'Jaket Q1',
            hargaModal: 30000,
            hargaJual: 50000,
            stok: 5,
          ),
        );
        final orderId = await pesananDao.createPesanan(
          produkId: produkId,
          jumlah: 3,
          marketplace: 'Shopee',
          tanggalPesan: today,
        );

        // 2. Complete order -> biaya 8500, laba 51500.
        await pesananDao.updateStatus(
          pesananId: orderId,
          statusBaru: StatusPesanan.dikirim,
        );
        await pesananDao.updateStatus(
          pesananId: orderId,
          statusBaru: StatusPesanan.selesai,
          tanggalSelesai: today,
        );

        // 3. Change master product price; snapshot must remain 30000 / 50000.
        final master = await produkDao.getById(produkId);
        await produkDao.update(
          master!.copyWith(hargaModal: 45000, hargaJual: 95000),
        );

        // 4. Close and reopen database (simulates app restart).
        await DatabaseHelper.instance.close();

        final produkAfterRestart = await produkDao.getById(produkId);
        expect(produkAfterRestart!.stok, 2);
        expect(produkAfterRestart.hargaJual, 95000);

        final detailAfterRestart = await pesananDao.getDetailById(orderId);
        expect(detailAfterRestart!.pesanan.hargaModalSnapshot, 30000);
        expect(detailAfterRestart.pesanan.hargaJualSnapshot, 50000);
        expect(detailAfterRestart.ringkasan.biayaPlatform, 8500);
        expect(detailAfterRestart.ringkasan.laba, 51500);

        final dashboard = await reportDao.getRingkasanDashboard(
          yearMonth: currentMonthKey,
        );
        expect(dashboard.totalStokTersedia, 2);
        expect(dashboard.pesananAktif, 0);
        expect(dashboard.labaBulanIni, 51500);

        final report = await reportDao.getLaporanBulanan(currentMonthKey);
        final trend = await reportDao.getTrenLabaBulanan(
          anchorMonth: DateTime.now(),
          jumlahBulan: 6,
        );
        expect(report.labaBersih, 51500);
        expect(trend.last.bulan, currentMonthKey);
        expect(trend.last.labaBersih, report.labaBersih);
      } finally {
        await DatabaseHelper.instance.resetForTest();
        if (await tempDir.exists()) {
          await tempDir.delete(recursive: true);
        }
      }
    },
  );

  testWidgets(
    'Q1 UI regression: Dashboard, Produk, Pesanan, and Laporan + Chart stay synchronized',
    (tester) async {
      await DatabaseHelper.instance.resetForTest(
        databasePath: inMemoryDatabasePath,
      );

      final produkDao = ProdukDao();
      final pesananDao = PesananDao();
      final today = DateFormatter.todayIsoDate();

      final produkId = await produkDao.insert(
        const Produk(
          nama: 'Jaket Q1',
          hargaModal: 30000,
          hargaJual: 50000,
          stok: 5,
        ),
      );
      final orderId = await pesananDao.createPesanan(
        produkId: produkId,
        jumlah: 3,
        marketplace: 'Shopee',
        tanggalPesan: today,
      );
      await pesananDao.updateStatus(
        pesananId: orderId,
        statusBaru: StatusPesanan.dikirim,
      );
      await pesananDao.updateStatus(
        pesananId: orderId,
        statusBaru: StatusPesanan.selesai,
        tanggalSelesai: today,
      );

      await tester.pumpWidget(const CatatanResellerApp());
      await tester.pumpAndSettle();

      // Dashboard check.
      expect(
        tester.widget<Text>(find.byKey(const Key('dashboard_laba_value'))).data,
        'Rp51.500',
      );
      expect(
        tester.widget<Text>(find.byKey(const Key('dashboard_stok_value'))).data,
        '2 unit',
      );
      expect(
        tester
            .widget<Text>(
              find.byKey(const Key('dashboard_pesanan_aktif_value')),
            )
            .data,
        '0 pesanan',
      );

      // Laporan & Chart check.
      await tester.tap(
        find.descendant(
          of: find.byType(NavigationBar),
          matching: find.text('Laporan'),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        tester
            .widget<Text>(find.byKey(const Key('laporan_laba_bersih_value')))
            .data,
        'Rp51.500',
      );
      expect(find.byKey(const Key('laporan_profit_chart')), findsOneWidget);
      expect(find.text('Jaket Q1'), findsOneWidget);
      expect(find.text('3 unit'), findsOneWidget);
    },
  );
}

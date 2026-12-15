import 'package:catatan_reseller/database/database_helper.dart';
import 'package:catatan_reseller/database/pesanan_dao.dart';
import 'package:catatan_reseller/database/produk_dao.dart';
import 'package:catatan_reseller/models/pesanan.dart';
import 'package:catatan_reseller/models/produk.dart';
import 'package:catatan_reseller/providers/dashboard_provider.dart';
import 'package:catatan_reseller/providers/laporan_provider.dart';
import 'package:catatan_reseller/providers/pesanan_provider.dart';
import 'package:catatan_reseller/providers/produk_provider.dart';
import 'package:catatan_reseller/services/business_rules.dart';
import 'package:catatan_reseller/services/pesanan_service.dart';
import 'package:catatan_reseller/services/produk_service.dart';
import 'package:catatan_reseller/services/report_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfiNoIsolate;
  });

  setUp(() async {
    await DatabaseHelper.instance.resetForTest(
      databasePath: inMemoryDatabasePath,
    );
  });

  tearDown(() async {
    await DatabaseHelper.instance.resetForTest();
  });

  group('BusinessRules (pure Dart)', () {
    test('centralizes tariff constants and computes fee/profit accurately', () {
      expect(BusinessRules.platformFeePercent, 5);
      expect(BusinessRules.fixedPlatformFee, 1000);

      final r1 = BusinessRules.hitungRingkasan(
        hargaModalSnapshot: 70000,
        hargaJualSnapshot: 100000,
        jumlah: 1,
      );
      expect(r1.biayaPlatform, 6000);
      expect(r1.laba, 24000);

      expect(BusinessRules.hitungBiayaPlatform(1010), 1051);
      expect(
        BusinessRules.isValidStatusTransition(
          StatusPesanan.dikemas,
          StatusPesanan.dikirim,
        ),
        isTrue,
      );
      expect(
        BusinessRules.isValidStatusTransition(
          StatusPesanan.retur,
          StatusPesanan.selesai,
        ),
        isFalse,
      );
      expect(BusinessRules.allowedNextStatuses(StatusPesanan.retur), isEmpty);
    });
  });

  group('Services & Providers (U1)', () {
    test(
      'ProdukProvider manages loading, CRUD, search, and error state cleanly',
      () async {
        final service = ProdukService();
        var notifyRefreshCount = 0;
        final provider = ProdukProvider(
          produkService: service,
          onDataChanged: () async {
            notifyRefreshCount++;
          },
        );

        await provider.loadProduk();
        expect(provider.isLoading, isFalse);
        expect(provider.error, isNull);
        expect(provider.items, isEmpty);

        final id = await provider.addProduk(
          const Produk(
            nama: 'Kaos Provider',
            hargaModal: 30000,
            hargaJual: 50000,
            stok: 5,
          ),
        );
        expect(provider.items, hasLength(1));
        expect(notifyRefreshCount, 1);

        await provider.updateProduk(provider.items.first.copyWith(stok: 8));
        expect(provider.items.first.stok, 8);
        expect(notifyRefreshCount, 2);

        await provider.search('tidak-ada');
        expect(provider.items, isEmpty);

        await provider.clearSearch();
        expect(provider.items, hasLength(1));

        await provider.deleteProduk(id);
        expect(provider.items, isEmpty);
        expect(notifyRefreshCount, 3);

        provider.dispose();
      },
    );

    test(
      'PesananProvider auto-refreshes Produk, Dashboard, Laporan, and Chart on order & retur',
      () async {
        final reportService = ReportService();
        final dashboardProvider = DashboardProvider(
          reportService: reportService,
          currentMonth: DateTime(2026, 12),
        );
        final laporanProvider = LaporanProvider(
          reportService: reportService,
          initialMonth: DateTime(2026, 12),
        );
        final produkProvider = ProdukProvider(
          produkService: ProdukService(),
          onDataChanged: () async {
            await dashboardProvider.loadDashboard();
          },
        );
        final pesananProvider = PesananProvider(
          pesananService: PesananService(),
          onDataChanged: () async {
            await Future.wait([
              produkProvider.loadProduk(),
              dashboardProvider.loadDashboard(),
              laporanProvider.loadLaporan(),
            ]);
          },
        );

        await Future.wait([
          produkProvider.loadProduk(),
          pesananProvider.loadPesanan(),
          dashboardProvider.loadDashboard(),
          laporanProvider.loadLaporan(),
        ]);

        // Add product -> Dashboard stock automatically becomes 5.
        final produkId = await produkProvider.addProduk(
          const Produk(
            nama: 'Produk U1',
            hargaModal: 70000,
            hargaJual: 100000,
            stok: 5,
          ),
        );
        expect(dashboardProvider.ringkasan!.totalStokTersedia, 5);

        // Create order 3 units -> Produk stock becomes 2, Dashboard active orders 1.
        final pesananId = await pesananProvider.createPesanan(
          produkId: produkId,
          jumlah: 3,
          marketplace: 'Shopee',
          tanggalPesan: '2026-12-01',
        );
        expect(produkProvider.items.first.stok, 2);
        expect(dashboardProvider.ringkasan!.totalStokTersedia, 2);
        expect(dashboardProvider.ringkasan!.pesananAktif, 1);

        // Transition Dikemas -> Dikirim -> Selesai -> Laporan & Dashboard & Chart become Rp74.000.
        await pesananProvider.updateStatus(
          pesananId: pesananId,
          statusBaru: StatusPesanan.dikirim,
        );
        await pesananProvider.updateStatus(
          pesananId: pesananId,
          statusBaru: StatusPesanan.selesai,
          tanggalSelesai: '2026-12-05',
        );

        expect(dashboardProvider.ringkasan!.pesananAktif, 0);
        expect(dashboardProvider.ringkasan!.labaBulanIni, 74000);
        expect(laporanProvider.laporan!.labaBersih, 74000);
        expect(laporanProvider.trenLaba.last.labaBersih, 74000);

        // Product with order history cannot be deleted via ProdukProvider.
        await expectLater(
          produkProvider.deleteProduk(produkId),
          throwsA(isA<ProdukHasHistoryException>()),
        );

        // Retur -> stock returns to 5, Dashboard & Laporan & Chart drop back to 0.
        await pesananProvider.updateStatus(
          pesananId: pesananId,
          statusBaru: StatusPesanan.retur,
        );
        expect(produkProvider.items.first.stok, 5);
        expect(dashboardProvider.ringkasan!.totalStokTersedia, 5);
        expect(dashboardProvider.ringkasan!.labaBulanIni, 0);
        expect(laporanProvider.laporan!.labaBersih, 0);
        expect(laporanProvider.trenLaba.last.labaBersih, 0);

        // Second Retur rejected.
        await expectLater(
          pesananProvider.updateStatus(
            pesananId: pesananId,
            statusBaru: StatusPesanan.retur,
          ),
          throwsA(isA<TransisiStatusTidakValidException>()),
        );

        pesananProvider.dispose();
        produkProvider.dispose();
        laporanProvider.dispose();
        dashboardProvider.dispose();
      },
    );
  });
}

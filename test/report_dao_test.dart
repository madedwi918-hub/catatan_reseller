import 'dart:io';

import 'package:catatan_reseller/database/database_helper.dart';
import 'package:catatan_reseller/database/pesanan_dao.dart';
import 'package:catatan_reseller/database/produk_dao.dart';
import 'package:catatan_reseller/database/report_dao.dart';
import 'package:catatan_reseller/models/pesanan.dart';
import 'package:catatan_reseller/models/produk.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  late Directory tempDir;
  late ProdukDao produkDao;
  late PesananDao pesananDao;
  late ReportDao reportDao;
  var counter = 0;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('catatan_reseller_r2_');
    counter++;
    final dbPath = p.join(tempDir.path, 'report_dao_$counter.db');
    await DatabaseHelper.instance.resetForTest(databasePath: dbPath);
    produkDao = ProdukDao();
    pesananDao = PesananDao();
    reportDao = ReportDao();
  });

  tearDown(() async {
    await DatabaseHelper.instance.resetForTest();
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  group('ReportDao R2', () {
    test(
      'includes only Selesai orders by tanggal_selesai month and excludes Dikemas, Dikirim, and Retur',
      () async {
        final produkId = await produkDao.insert(
          const Produk(
            nama: 'Kaos Polos',
            hargaModal: 70000,
            hargaJual: 100000,
            stok: 20,
          ),
        );

        // Ordered in Nov, completed in Dec -> must count in 2026-12, NOT 2026-11.
        // 1 x 100000 modal 70000 -> biaya 6000, laba 24000.
        final selesaiDec = await pesananDao.createPesanan(
          produkId: produkId,
          jumlah: 1,
          marketplace: 'Shopee',
          tanggalPesan: '2026-11-29',
        );
        await pesananDao.updateStatus(
          pesananId: selesaiDec,
          statusBaru: StatusPesanan.dikirim,
        );
        await pesananDao.updateStatus(
          pesananId: selesaiDec,
          statusBaru: StatusPesanan.selesai,
          tanggalSelesai: '2026-12-02',
        );

        // Dikemas -> must NOT enter report.
        await pesananDao.createPesanan(
          produkId: produkId,
          jumlah: 2,
          marketplace: 'Shopee',
          tanggalPesan: '2026-12-05',
        );

        // Dikirim -> must NOT enter report.
        final dikirimId = await pesananDao.createPesanan(
          produkId: produkId,
          jumlah: 2,
          marketplace: 'Tokopedia',
          tanggalPesan: '2026-12-06',
        );
        await pesananDao.updateStatus(
          pesananId: dikirimId,
          statusBaru: StatusPesanan.dikirim,
        );

        // Retur from Dikemas -> must NOT enter report.
        final returId = await pesananDao.createPesanan(
          produkId: produkId,
          jumlah: 2,
          marketplace: 'Lazada',
          tanggalPesan: '2026-12-07',
        );
        await pesananDao.updateStatus(
          pesananId: returId,
          statusBaru: StatusPesanan.retur,
        );

        final novReport = await reportDao.getLaporanBulanan('2026-11');
        expect(novReport.jumlahPesananSelesai, 0);
        expect(novReport.labaBersih, 0);
        expect(novReport.produkTerlaris, isEmpty);

        final decReport = await reportDao.getLaporanBulanan('2026-12');
        expect(decReport.jumlahPesananSelesai, 1);
        expect(decReport.totalUnitTerjual, 1);
        expect(decReport.totalJual, 100000);
        expect(decReport.totalModal, 70000);
        expect(decReport.totalBiayaPlatform, 6000);
        expect(decReport.labaBersih, 24000);
      },
    );

    test(
      'removes previously Selesai order from its completion month when later returned',
      () async {
        final produkId = await produkDao.insert(
          const Produk(
            nama: 'Hoodie Fleece',
            hargaModal: 30000,
            hargaJual: 50000,
            stok: 10,
          ),
        );

        // 3 x 50000 modal 30000 -> biaya 8500, laba 51500
        final orderId = await pesananDao.createPesanan(
          produkId: produkId,
          jumlah: 3,
          marketplace: 'Shopee',
          tanggalPesan: '2026-12-01',
        );
        await pesananDao.updateStatus(
          pesananId: orderId,
          statusBaru: StatusPesanan.dikirim,
        );
        await pesananDao.updateStatus(
          pesananId: orderId,
          statusBaru: StatusPesanan.selesai,
          tanggalSelesai: '2026-12-04',
        );

        final beforeRetur = await reportDao.getLaporanBulanan('2026-12');
        expect(beforeRetur.labaBersih, 51500);
        expect(beforeRetur.produkTerlaris, hasLength(1));

        await pesananDao.updateStatus(
          pesananId: orderId,
          statusBaru: StatusPesanan.retur,
        );

        final afterRetur = await reportDao.getLaporanBulanan('2026-12');
        expect(afterRetur.jumlahPesananSelesai, 0);
        expect(afterRetur.totalUnitTerjual, 0);
        expect(afterRetur.labaBersih, 0);
        expect(afterRetur.produkTerlaris, isEmpty);
      },
    );

    test(
      'ranks top-selling products by total Selesai units (not order count) with alphabetical name tie-break',
      () async {
        final idA = await produkDao.insert(
          const Produk(
            nama: 'Alpha Bag',
            hargaModal: 20000,
            hargaJual: 40000,
            stok: 20,
          ),
        );
        final idB = await produkDao.insert(
          const Produk(
            nama: 'Beta Hat',
            hargaModal: 20000,
            hargaJual: 40000,
            stok: 20,
          ),
        );
        final idC = await produkDao.insert(
          const Produk(
            nama: 'Gamma Shirt',
            hargaModal: 20000,
            hargaJual: 40000,
            stok: 20,
          ),
        );

        // Gamma Shirt: 1 order of 5 units -> total 5 units (must be #1).
        final oGamma = await pesananDao.createPesanan(
          produkId: idC,
          jumlah: 5,
          marketplace: 'Shopee',
          tanggalPesan: '2026-12-01',
        );
        await pesananDao.updateStatus(
          pesananId: oGamma,
          statusBaru: StatusPesanan.dikirim,
        );
        await pesananDao.updateStatus(
          pesananId: oGamma,
          statusBaru: StatusPesanan.selesai,
          tanggalSelesai: '2026-12-02',
        );

        // Beta Hat: 3 orders of 1 unit each -> total 3 units (more orders than Gamma, fewer units!).
        for (var i = 0; i < 3; i++) {
          final id = await pesananDao.createPesanan(
            produkId: idB,
            jumlah: 1,
            marketplace: 'Tokopedia',
            tanggalPesan: '2026-12-03',
          );
          await pesananDao.updateStatus(
            pesananId: id,
            statusBaru: StatusPesanan.dikirim,
          );
          await pesananDao.updateStatus(
            pesananId: id,
            statusBaru: StatusPesanan.selesai,
            tanggalSelesai: '2026-12-04',
          );
        }

        // Alpha Bag: 1 order of 3 units -> ties with Beta Hat (3 units), wins tie-break alphabetically!
        final oAlpha = await pesananDao.createPesanan(
          produkId: idA,
          jumlah: 3,
          marketplace: 'Lazada',
          tanggalPesan: '2026-12-05',
        );
        await pesananDao.updateStatus(
          pesananId: oAlpha,
          statusBaru: StatusPesanan.dikirim,
        );
        await pesananDao.updateStatus(
          pesananId: oAlpha,
          statusBaru: StatusPesanan.selesai,
          tanggalSelesai: '2026-12-06',
        );

        final ranking = await reportDao.getProdukTerlaris('2026-12');
        expect(ranking.map((e) => e.namaProduk).toList(), [
          'Gamma Shirt',
          'Alpha Bag',
          'Beta Hat',
        ]);
        expect(ranking.map((e) => e.totalUnitTerjual).toList(), [5, 3, 3]);
      },
    );

    test(
      'B1: getTrenLabaBulanan matches getLaporanBulanan across positive, zero, and negative months',
      () async {
        final pUntung = await produkDao.insert(
          const Produk(
            nama: 'Produk Untung',
            hargaModal: 70000,
            hargaJual: 100000,
            stok: 10,
          ),
        );
        final pRugi = await produkDao.insert(
          const Produk(
            nama: 'Produk Rugi',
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

        // Oct 2026: -1500 (negative profit)
        final oOct = await pesananDao.createPesanan(
          produkId: pRugi,
          jumlah: 1,
          marketplace: 'Tokopedia',
          tanggalPesan: '2026-10-01',
        );
        await pesananDao.updateStatus(
          pesananId: oOct,
          statusBaru: StatusPesanan.dikirim,
        );
        await pesananDao.updateStatus(
          pesananId: oOct,
          statusBaru: StatusPesanan.selesai,
          tanggalSelesai: '2026-10-03',
        );

        // Sep 2026: Selesai then Retur -> must be 0
        final oSep = await pesananDao.createPesanan(
          produkId: pUntung,
          jumlah: 1,
          marketplace: 'Lazada',
          tanggalPesan: '2026-09-01',
        );
        await pesananDao.updateStatus(
          pesananId: oSep,
          statusBaru: StatusPesanan.dikirim,
        );
        await pesananDao.updateStatus(
          pesananId: oSep,
          statusBaru: StatusPesanan.selesai,
          tanggalSelesai: '2026-09-02',
        );
        await pesananDao.updateStatus(
          pesananId: oSep,
          statusBaru: StatusPesanan.retur,
        );

        final trend = await reportDao.getTrenLabaBulanan(
          anchorMonth: DateTime(2026, 12),
          jumlahBulan: 6,
        );

        expect(trend, const [
          LabaBulananPoint(bulan: '2026-07', labaBersih: 0),
          LabaBulananPoint(bulan: '2026-08', labaBersih: 0),
          LabaBulananPoint(bulan: '2026-09', labaBersih: 0),
          LabaBulananPoint(bulan: '2026-10', labaBersih: -1500),
          LabaBulananPoint(bulan: '2026-11', labaBersih: 0),
          LabaBulananPoint(bulan: '2026-12', labaBersih: 24000),
        ]);

        // Cross-check every point against getLaporanBulanan directly.
        for (final point in trend) {
          final report = await reportDao.getLaporanBulanan(point.bulan);
          expect(point.labaBersih, report.labaBersih);
        }
      },
    );
  });
}

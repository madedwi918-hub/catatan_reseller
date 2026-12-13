import 'dart:io';

import 'package:catatan_reseller/database/database_helper.dart';
import 'package:catatan_reseller/database/pesanan_dao.dart';
import 'package:catatan_reseller/database/produk_dao.dart';
import 'package:catatan_reseller/models/pesanan.dart';
import 'package:catatan_reseller/models/produk.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  late Directory tempDir;
  late ProdukDao produkDao;
  late PesananDao pesananDao;
  var counter = 0;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('catatan_reseller_o1_');
    counter++;
    final dbPath = p.join(tempDir.path, 'pesanan_dao_$counter.db');
    await DatabaseHelper.instance.resetForTest(databasePath: dbPath);
    produkDao = ProdukDao();
    pesananDao = PesananDao();
  });

  tearDown(() async {
    await DatabaseHelper.instance.resetForTest();
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  group('PesananDao O1 - Pembuatan Pesanan, Stok Atomik, Snapshot, Rollback', () {
    test(
      'creates order of 3 units from stock 5 -> stock becomes 2 and computes fee/profit',
      () async {
        final produkId = await produkDao.insert(
          const Produk(
            nama: 'Kaos Premium',
            hargaModal: 30000,
            hargaJual: 50000,
            stok: 5,
          ),
        );

        final pesananId = await pesananDao.createPesanan(
          produkId: produkId,
          jumlah: 3,
          marketplace: 'Shopee',
          tanggalPesan: '2026-12-13',
        );

        final produkAfter = await produkDao.getById(produkId);
        expect(produkAfter!.stok, 2);

        final detail = await pesananDao.getDetailById(pesananId);
        expect(detail, isNotNull);
        expect(detail!.namaProduk, 'Kaos Premium');
        expect(detail.pesanan.status, StatusPesanan.dikemas);
        expect(detail.pesanan.tanggalPesan, '2026-12-13');
        expect(detail.pesanan.tanggalSelesai, isNull);
        expect(detail.pesanan.hargaModalSnapshot, 30000);
        expect(detail.pesanan.hargaJualSnapshot, 50000);

        // 3 x 50000 = 150000; modal = 90000; biaya = 7500 + 1000 = 8500; laba = 51500
        expect(detail.ringkasan.totalJual, 150000);
        expect(detail.ringkasan.totalModal, 90000);
        expect(detail.ringkasan.biayaPlatform, 8500);
        expect(detail.ringkasan.laba, 51500);
      },
    );

    test(
      'rejects jumlah 0, negative jumlah, jumlah exceeding stock, empty marketplace, and unknown product without changing stock',
      () async {
        final produkId = await produkDao.insert(
          const Produk(
            nama: 'Hoodie',
            hargaModal: 70000,
            hargaJual: 100000,
            stok: 5,
          ),
        );

        await expectLater(
          pesananDao.createPesanan(
            produkId: produkId,
            jumlah: 0,
            marketplace: 'Shopee',
          ),
          throwsArgumentError,
        );

        await expectLater(
          pesananDao.createPesanan(
            produkId: produkId,
            jumlah: -2,
            marketplace: 'Shopee',
          ),
          throwsArgumentError,
        );

        await expectLater(
          pesananDao.createPesanan(
            produkId: produkId,
            jumlah: 6,
            marketplace: 'Shopee',
          ),
          throwsA(isA<StokTidakCukupException>()),
        );

        await expectLater(
          pesananDao.createPesanan(
            produkId: produkId,
            jumlah: 1,
            marketplace: '   ',
          ),
          throwsArgumentError,
        );

        await expectLater(
          pesananDao.createPesanan(
            produkId: 9999,
            jumlah: 1,
            marketplace: 'Shopee',
          ),
          throwsA(isA<ProdukTidakDitemukanException>()),
        );

        final produkAfter = await produkDao.getById(produkId);
        expect(produkAfter!.stok, 5);
        expect(await pesananDao.getAllWithProduk(), isEmpty);
      },
    );

    test(
      'rolls back stock deduction atomically if transaction fails after stock update',
      () async {
        final produkId = await produkDao.insert(
          const Produk(
            nama: 'Jaket',
            hargaModal: 60000,
            hargaJual: 110000,
            stok: 5,
          ),
        );

        await expectLater(
          pesananDao.createPesanan(
            produkId: produkId,
            jumlah: 3,
            marketplace: 'Tokopedia',
            beforeInsertHook: (_) async {
              throw Exception('Simulasi kegagalan di tengah transaksi');
            },
          ),
          throwsException,
        );

        // Stock must remain 5 and no order should be persisted.
        final produkAfter = await produkDao.getById(produkId);
        expect(produkAfter!.stok, 5);
        expect(await pesananDao.getAllWithProduk(), isEmpty);
      },
    );

    test(
      'keeps price snapshots immutable after master product price changes',
      () async {
        final produkId = await produkDao.insert(
          const Produk(
            nama: 'Tas Ransel',
            hargaModal: 70000,
            hargaJual: 100000,
            stok: 10,
          ),
        );

        final pesananId = await pesananDao.createPesanan(
          produkId: produkId,
          jumlah: 1,
          marketplace: 'Shopee',
          tanggalPesan: '2026-12-10',
        );

        // Change master product price after order is recorded.
        final master = await produkDao.getById(produkId);
        await produkDao.update(
          master!.copyWith(hargaModal: 85000, hargaJual: 150000),
        );

        final detail = await pesananDao.getDetailById(pesananId);
        expect(detail!.pesanan.hargaModalSnapshot, 70000);
        expect(detail.pesanan.hargaJualSnapshot, 100000);
        expect(detail.ringkasan.biayaPlatform, 6000);
        expect(detail.ringkasan.laba, 24000);
      },
    );

    test(
      'transitions status atomically, restores stock once on Retur, and rejects invalid transitions',
      () async {
        final produkId = await produkDao.insert(
          const Produk(
            nama: 'Sepatu Lari',
            hargaModal: 70000,
            hargaJual: 100000,
            stok: 5,
          ),
        );

        final pesananId = await pesananDao.createPesanan(
          produkId: produkId,
          jumlah: 3,
          marketplace: 'Lazada',
          tanggalPesan: '2026-12-10',
        );
        expect((await produkDao.getById(produkId))!.stok, 2);

        // Invalid: Dikemas -> Selesai directly is rejected.
        await expectLater(
          pesananDao.updateStatus(
            pesananId: pesananId,
            statusBaru: StatusPesanan.selesai,
          ),
          throwsA(isA<TransisiStatusTidakValidException>()),
        );

        // Valid: Dikemas -> Dikirim -> Selesai.
        await pesananDao.updateStatus(
          pesananId: pesananId,
          statusBaru: StatusPesanan.dikirim,
        );
        expect(
          (await pesananDao.getById(pesananId))!.status,
          StatusPesanan.dikirim,
        );

        await pesananDao.updateStatus(
          pesananId: pesananId,
          statusBaru: StatusPesanan.selesai,
          tanggalSelesai: '2026-12-13',
        );
        final selesai = await pesananDao.getById(pesananId);
        expect(selesai!.status, StatusPesanan.selesai);
        expect(selesai.tanggalSelesai, '2026-12-13');

        // Rollback check on Retur failure: stock stays 2 and status stays Selesai.
        await expectLater(
          pesananDao.updateStatus(
            pesananId: pesananId,
            statusBaru: StatusPesanan.retur,
            afterStatusUpdateHook: (_) async {
              throw Exception('Simulasi gagal saat retur');
            },
          ),
          throwsException,
        );
        expect((await produkDao.getById(produkId))!.stok, 2);
        expect(
          (await pesananDao.getById(pesananId))!.status,
          StatusPesanan.selesai,
        );

        // Valid Retur from Selesai -> stock returns to 5, laba becomes 0.
        await pesananDao.updateStatus(
          pesananId: pesananId,
          statusBaru: StatusPesanan.retur,
        );
        expect((await produkDao.getById(produkId))!.stok, 5);
        final returnedDetail = await pesananDao.getDetailById(pesananId);
        expect(returnedDetail!.pesanan.status, StatusPesanan.retur);
        expect(returnedDetail.ringkasan.laba, 0);

        // Second Retur (Retur -> Retur) rejected and stock stays 5.
        await expectLater(
          pesananDao.updateStatus(
            pesananId: pesananId,
            statusBaru: StatusPesanan.retur,
          ),
          throwsA(isA<TransisiStatusTidakValidException>()),
        );
        expect((await produkDao.getById(produkId))!.stok, 5);
      },
    );

    test('filters orders by status via getAllWithProduk', () async {
      final produkId = await produkDao.insert(
        const Produk(
          nama: 'Celana Pendek',
          hargaModal: 20000,
          hargaJual: 40000,
          stok: 10,
        ),
      );

      final id1 = await pesananDao.createPesanan(
        produkId: produkId,
        jumlah: 1,
        marketplace: 'Shopee',
        tanggalPesan: '2026-12-11',
      );
      final id2 = await pesananDao.createPesanan(
        produkId: produkId,
        jumlah: 2,
        marketplace: 'Tokopedia',
        tanggalPesan: '2026-12-12',
      );

      await pesananDao.updateStatus(
        pesananId: id2,
        statusBaru: StatusPesanan.dikirim,
      );

      final all = await pesananDao.getAllWithProduk();
      expect(all.map((e) => e.pesanan.id).toList(), [id2, id1]);

      final dikemas = await pesananDao.getAllWithProduk(
        status: StatusPesanan.dikemas,
      );
      expect(dikemas.map((e) => e.pesanan.id).toList(), [id1]);

      final dikirim = await pesananDao.getAllWithProduk(
        status: StatusPesanan.dikirim,
      );
      expect(dikirim.map((e) => e.pesanan.id).toList(), [id2]);
    });

    test(
      'allows Retur from Dikemas and Dikirim restoring stock once each, and excludes returned Selesai order from monthly report',
      () async {
        final produkId = await produkDao.insert(
          const Produk(
            nama: 'Sweater Rajut',
            hargaModal: 50000,
            hargaJual: 100000,
            stok: 10,
          ),
        );

        // Order 1: Dikemas -> Retur (2 units)
        final idDikemas = await pesananDao.createPesanan(
          produkId: produkId,
          jumlah: 2,
          marketplace: 'Shopee',
          tanggalPesan: '2026-12-01',
        );
        expect((await produkDao.getById(produkId))!.stok, 8);
        await pesananDao.updateStatus(
          pesananId: idDikemas,
          statusBaru: StatusPesanan.retur,
        );
        expect((await produkDao.getById(produkId))!.stok, 10);
        expect((await pesananDao.getDetailById(idDikemas))!.ringkasan.laba, 0);

        // Order 2: Dikemas -> Dikirim -> Retur (3 units)
        final idDikirim = await pesananDao.createPesanan(
          produkId: produkId,
          jumlah: 3,
          marketplace: 'Tokopedia',
          tanggalPesan: '2026-12-02',
        );
        expect((await produkDao.getById(produkId))!.stok, 7);
        await pesananDao.updateStatus(
          pesananId: idDikirim,
          statusBaru: StatusPesanan.dikirim,
        );
        await pesananDao.updateStatus(
          pesananId: idDikirim,
          statusBaru: StatusPesanan.retur,
        );
        expect((await produkDao.getById(produkId))!.stok, 10);
        expect((await pesananDao.getDetailById(idDikirim))!.ringkasan.laba, 0);

        // Order 3: Dikemas -> Dikirim -> Selesai (3 units) -> included in 2026-12 report -> then Retur -> excluded.
        final idSelesai = await pesananDao.createPesanan(
          produkId: produkId,
          jumlah: 3,
          marketplace: 'Lazada',
          tanggalPesan: '2026-12-03',
        );
        await pesananDao.updateStatus(
          pesananId: idSelesai,
          statusBaru: StatusPesanan.dikirim,
        );
        await pesananDao.updateStatus(
          pesananId: idSelesai,
          statusBaru: StatusPesanan.selesai,
          tanggalSelesai: '2026-12-05',
        );
        expect((await produkDao.getById(produkId))!.stok, 7);

        final db = await DatabaseHelper.instance.database;
        final selesaiBeforeRetur = await db.query(
          DatabaseHelper.tablePesanan,
          where: 'status = ? AND tanggal_selesai LIKE ?',
          whereArgs: ['Selesai', '2026-12%'],
        );
        expect(selesaiBeforeRetur, hasLength(1));

        await pesananDao.updateStatus(
          pesananId: idSelesai,
          statusBaru: StatusPesanan.retur,
        );
        expect((await produkDao.getById(produkId))!.stok, 10);

        final selesaiAfterRetur = await db.query(
          DatabaseHelper.tablePesanan,
          where: 'status = ? AND tanggal_selesai LIKE ?',
          whereArgs: ['Selesai', '2026-12%'],
        );
        expect(selesaiAfterRetur, isEmpty);
      },
    );
  });
}

import 'dart:io';

import 'package:catatan_reseller/database/database_helper.dart';
import 'package:catatan_reseller/database/produk_dao.dart';
import 'package:catatan_reseller/models/produk.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  late Directory tempDir;
  late ProdukDao dao;
  var counter = 0;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('catatan_reseller_p1_');
    counter++;
    final dbPath = p.join(tempDir.path, 'produk_dao_$counter.db');
    await DatabaseHelper.instance.resetForTest(databasePath: dbPath);
    dao = ProdukDao();
  });

  tearDown(() async {
    await DatabaseHelper.instance.resetForTest();
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  group('ProdukDao', () {
    test(
      'inserts, reads, updates, and lists products ordered by name',
      () async {
        final idB = await dao.insert(
          const Produk(
            nama: '  Jaket Bomber  ',
            hargaModal: 80000,
            hargaJual: 140000,
            stok: 6,
          ),
        );
        final idA = await dao.insert(
          const Produk(
            nama: 'Baju Koko',
            hargaModal: 50000,
            hargaJual: 95000,
            stok: 10,
          ),
        );

        final loadedB = await dao.getById(idB);
        expect(loadedB, isNotNull);
        expect(loadedB!.nama, 'Jaket Bomber');
        expect(loadedB.hargaModal, 80000);
        expect(loadedB.hargaJual, 140000);
        expect(loadedB.stok, 6);

        final all = await dao.getAll();
        expect(all.map((p) => p.id).toList(), [idA, idB]);

        final updatedCount = await dao.update(
          loadedB.copyWith(hargaJual: 150000, stok: 9),
        );
        expect(updatedCount, 1);

        final afterUpdate = await dao.getById(idB);
        expect(afterUpdate!.hargaJual, 150000);
        expect(afterUpdate.stok, 9);
      },
    );

    test('rejects invalid input on insert and update', () async {
      await expectLater(
        dao.insert(
          const Produk(nama: '   ', hargaModal: 1000, hargaJual: 2000, stok: 1),
        ),
        throwsArgumentError,
      );
      await expectLater(
        dao.insert(
          const Produk(nama: 'A', hargaModal: -1, hargaJual: 2000, stok: 1),
        ),
        throwsArgumentError,
      );
      await expectLater(
        dao.insert(
          const Produk(nama: 'A', hargaModal: 1000, hargaJual: 0, stok: 1),
        ),
        throwsArgumentError,
      );
      await expectLater(
        dao.insert(
          const Produk(nama: 'A', hargaModal: 1000, hargaJual: 2000, stok: -1),
        ),
        throwsArgumentError,
      );
      await expectLater(
        dao.update(
          const Produk(
            nama: 'No ID',
            hargaModal: 1000,
            hargaJual: 2000,
            stok: 1,
          ),
        ),
        throwsArgumentError,
      );
    });

    test(
      'searches products by name case-insensitively with safe parameters',
      () async {
        await dao.insert(
          const Produk(
            nama: 'Kaos Polos Hitam',
            hargaModal: 25000,
            hargaJual: 50000,
            stok: 12,
          ),
        );
        await dao.insert(
          const Produk(
            nama: 'Kemeja Flanel',
            hargaModal: 60000,
            hargaJual: 110000,
            stok: 4,
          ),
        );
        await dao.insert(
          const Produk(
            nama: 'Kaos Oversize Putih',
            hargaModal: 30000,
            hargaJual: 65000,
            stok: 8,
          ),
        );

        final kaosMatches = await dao.searchByName('KAOS');
        expect(kaosMatches, hasLength(2));
        expect(kaosMatches.map((e) => e.nama).toList(), [
          'Kaos Oversize Putih',
          'Kaos Polos Hitam',
        ]);

        final flanelMatches = await dao.searchByName('flanel');
        expect(flanelMatches, hasLength(1));
        expect(flanelMatches.first.nama, 'Kemeja Flanel');

        // Ensure SQL injection-like input is handled safely via parameters.
        final injectionAttempt = await dao.searchByName("' OR '1'='1");
        expect(injectionAttempt, isEmpty);
      },
    );

    test(
      'checks order history and prevents deleting referenced product',
      () async {
        final freeId = await dao.insert(
          const Produk(
            nama: 'Produk Tanpa Pesanan',
            hargaModal: 10000,
            hargaJual: 20000,
            stok: 5,
          ),
        );
        final usedId = await dao.insert(
          const Produk(
            nama: 'Produk Bertransaksi',
            hargaModal: 15000,
            hargaJual: 30000,
            stok: 5,
          ),
        );

        final db = await DatabaseHelper.instance.database;
        await db.insert('pesanan', {
          'produk_id': usedId,
          'jumlah': 1,
          'marketplace': 'Shopee',
          'harga_modal_snapshot': 15000,
          'harga_jual_snapshot': 30000,
          'tanggal_pesan': '2026-12-13',
          'tanggal_selesai': null,
          'status': 'Dikemas',
        });

        expect(await dao.hasRiwayatPesanan(freeId), isFalse);
        expect(await dao.hasRiwayatPesanan(usedId), isTrue);

        // Deleting product without history succeeds.
        expect(await dao.delete(freeId), 1);
        expect(await dao.getById(freeId), isNull);

        // Deleting product with history throws ProdukHasHistoryException.
        await expectLater(
          dao.delete(usedId),
          throwsA(isA<ProdukHasHistoryException>()),
        );
        expect(await dao.getById(usedId), isNotNull);
      },
    );
  });
}

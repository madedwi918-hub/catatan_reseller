import 'dart:io';

import 'package:catatan_reseller/database/database_helper.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  late Directory tempDir;
  late String dbFilePath;
  var testCounter = 0;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('catatan_reseller_f2_');
    testCounter++;
    dbFilePath = p.join(tempDir.path, 'test_db_$testCounter.db');
    await DatabaseHelper.instance.resetForTest(databasePath: dbFilePath);
  });

  tearDown(() async {
    await DatabaseHelper.instance.resetForTest();
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  group('DatabaseHelper F2', () {
    test('returns singleton instance', () {
      expect(
        identical(DatabaseHelper.instance, DatabaseHelper.instance),
        isTrue,
      );
    });

    test('creates version 1 schema, indexes, and enables foreign keys', () async {
      final db = await DatabaseHelper.instance.database;

      final versionRows = await db.rawQuery('PRAGMA user_version');
      expect(versionRows.first['user_version'], 1);

      final fkRows = await db.rawQuery('PRAGMA foreign_keys');
      expect(fkRows.first['foreign_keys'], 1);

      final tables = await db.rawQuery(
        "SELECT name FROM sqlite_master WHERE type = 'table' AND name IN ('produk', 'pesanan')",
      );
      expect(
        tables.map((row) => row['name']).toSet(),
        equals({'produk', 'pesanan'}),
      );

      final indexes = await db.rawQuery(
        "SELECT name FROM sqlite_master WHERE type = 'index' AND tbl_name = 'pesanan'",
      );
      expect(
        indexes.map((row) => row['name']).toSet(),
        containsAll({
          'idx_pesanan_produk_id',
          'idx_pesanan_status',
          'idx_pesanan_tanggal_selesai',
        }),
      );
    });

    test('enforces CHECK and NOT NULL constraints on produk', () async {
      final db = await DatabaseHelper.instance.database;

      final validId = await db.insert('produk', {
        'nama': 'Kaos Polos',
        'harga_modal': 0,
        'harga_jual': 1000,
        'stok': 0,
      });
      expect(validId, greaterThan(0));

      await expectLater(
        db.insert('produk', {
          'nama': 'Modal Negatif',
          'harga_modal': -1,
          'harga_jual': 1000,
          'stok': 1,
        }),
        throwsA(isA<DatabaseException>()),
      );

      await expectLater(
        db.insert('produk', {
          'nama': 'Jual Nol',
          'harga_modal': 500,
          'harga_jual': 0,
          'stok': 1,
        }),
        throwsA(isA<DatabaseException>()),
      );

      await expectLater(
        db.insert('produk', {
          'nama': 'Stok Negatif',
          'harga_modal': 500,
          'harga_jual': 1000,
          'stok': -1,
        }),
        throwsA(isA<DatabaseException>()),
      );

      await expectLater(
        db.insert('produk', {
          'nama': null,
          'harga_modal': 500,
          'harga_jual': 1000,
          'stok': 1,
        }),
        throwsA(isA<DatabaseException>()),
      );
    });

    test(
      'rejects invalid foreign keys and restricts deleting referenced produk',
      () async {
        final db = await DatabaseHelper.instance.database;

        // Invalid produk_id must fail due to active foreign key constraint.
        await expectLater(
          db.insert('pesanan', {
            'produk_id': 9999,
            'jumlah': 1,
            'marketplace': 'Shopee',
            'harga_modal_snapshot': 50000,
            'harga_jual_snapshot': 75000,
            'tanggal_pesan': '2026-12-13',
            'tanggal_selesai': null,
            'status': 'Dikemas',
          }),
          throwsA(isA<DatabaseException>()),
        );

        final produkId = await db.insert('produk', {
          'nama': 'Hoodie',
          'harga_modal': 70000,
          'harga_jual': 120000,
          'stok': 10,
        });

        await db.insert('pesanan', {
          'produk_id': produkId,
          'jumlah': 2,
          'marketplace': 'Tokopedia',
          'harga_modal_snapshot': 70000,
          'harga_jual_snapshot': 120000,
          'tanggal_pesan': '2026-12-13',
          'tanggal_selesai': null,
          'status': 'Dikemas',
        });

        // Deleting a referenced product must be rejected by ON DELETE RESTRICT.
        await expectLater(
          db.delete('produk', where: 'id = ?', whereArgs: [produkId]),
          throwsA(isA<DatabaseException>()),
        );
      },
    );

    test('enforces CHECK constraints on pesanan', () async {
      final db = await DatabaseHelper.instance.database;
      final produkId = await db.insert('produk', {
        'nama': 'Jaket Denim',
        'harga_modal': 80000,
        'harga_jual': 150000,
        'stok': 5,
      });

      for (final status in ['Dikemas', 'Dikirim', 'Selesai', 'Retur']) {
        final id = await db.insert('pesanan', {
          'produk_id': produkId,
          'jumlah': 1,
          'marketplace': 'Shopee',
          'harga_modal_snapshot': 0,
          'harga_jual_snapshot': 1,
          'tanggal_pesan': '2026-12-13',
          'tanggal_selesai': status == 'Selesai' ? '2026-12-13' : null,
          'status': status,
        });
        expect(id, greaterThan(0));
      }

      // Invalid jumlah (<= 0)
      await expectLater(
        db.insert('pesanan', {
          'produk_id': produkId,
          'jumlah': 0,
          'marketplace': 'Shopee',
          'harga_modal_snapshot': 80000,
          'harga_jual_snapshot': 150000,
          'tanggal_pesan': '2026-12-13',
          'tanggal_selesai': null,
          'status': 'Dikemas',
        }),
        throwsA(isA<DatabaseException>()),
      );

      // Invalid harga_modal_snapshot (< 0)
      await expectLater(
        db.insert('pesanan', {
          'produk_id': produkId,
          'jumlah': 1,
          'marketplace': 'Shopee',
          'harga_modal_snapshot': -100,
          'harga_jual_snapshot': 150000,
          'tanggal_pesan': '2026-12-13',
          'tanggal_selesai': null,
          'status': 'Dikemas',
        }),
        throwsA(isA<DatabaseException>()),
      );

      // Invalid harga_jual_snapshot (<= 0)
      await expectLater(
        db.insert('pesanan', {
          'produk_id': produkId,
          'jumlah': 1,
          'marketplace': 'Shopee',
          'harga_modal_snapshot': 80000,
          'harga_jual_snapshot': 0,
          'tanggal_pesan': '2026-12-13',
          'tanggal_selesai': null,
          'status': 'Dikemas',
        }),
        throwsA(isA<DatabaseException>()),
      );

      // Invalid status
      await expectLater(
        db.insert('pesanan', {
          'produk_id': produkId,
          'jumlah': 1,
          'marketplace': 'Shopee',
          'harga_modal_snapshot': 80000,
          'harga_jual_snapshot': 150000,
          'tanggal_pesan': '2026-12-13',
          'tanggal_selesai': null,
          'status': 'Dibatalkan',
        }),
        throwsA(isA<DatabaseException>()),
      );
    });

    test('persists data across close and reopen', () async {
      final db1 = await DatabaseHelper.instance.database;

      final produkId = await db1.insert('produk', {
        'nama': 'Totebag Kanvas',
        'harga_modal': 20000,
        'harga_jual': 45000,
        'stok': 12,
      });

      final pesananId = await db1.insert('pesanan', {
        'produk_id': produkId,
        'jumlah': 3,
        'marketplace': 'Lazada',
        'harga_modal_snapshot': 20000,
        'harga_jual_snapshot': 45000,
        'tanggal_pesan': '2026-12-13',
        'tanggal_selesai': '2026-12-13',
        'status': 'Selesai',
      });

      await DatabaseHelper.instance.close();

      final db2 = await DatabaseHelper.instance.database;
      expect(identical(db1, db2), isFalse);

      final fkRows = await db2.rawQuery('PRAGMA foreign_keys');
      expect(fkRows.first['foreign_keys'], 1);

      final produkRows = await db2.query(
        'produk',
        where: 'id = ?',
        whereArgs: [produkId],
      );
      expect(produkRows, hasLength(1));
      expect(produkRows.first['nama'], 'Totebag Kanvas');
      expect(produkRows.first['stok'], 12);

      final pesananRows = await db2.query(
        'pesanan',
        where: 'id = ?',
        whereArgs: [pesananId],
      );
      expect(pesananRows, hasLength(1));
      expect(pesananRows.first['produk_id'], produkId);
      expect(pesananRows.first['jumlah'], 3);
      expect(pesananRows.first['marketplace'], 'Lazada');
      expect(pesananRows.first['status'], 'Selesai');
    });
  });
}

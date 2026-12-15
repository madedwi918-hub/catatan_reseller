import 'dart:async';

import 'package:catatan_reseller/database/database_helper.dart';
import 'package:catatan_reseller/database/produk_dao.dart';
import 'package:catatan_reseller/models/produk.dart';
import 'package:catatan_reseller/screens/produk_form_page.dart';
import 'package:catatan_reseller/screens/produk_page.dart';
import 'package:catatan_reseller/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class _ControlledProdukDao extends ProdukDao {
  _ControlledProdukDao({this.onGetAll, this.onInsert});

  final Future<List<Produk>> Function(String? query)? onGetAll;
  final Future<int> Function(Produk produk)? onInsert;

  @override
  Future<List<Produk>> getAll({String? query}) {
    if (onGetAll != null) return onGetAll!(query);
    return super.getAll(query: query);
  }

  @override
  Future<int> insert(Produk produk) {
    if (onInsert != null) return onInsert!(produk);
    return super.insert(produk);
  }
}

Widget _wrapPage(Widget child) {
  return MaterialApp(
    theme: AppTheme.lightTheme,
    home: Scaffold(body: child),
  );
}

void main() {
  late ProdukDao dao;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfiNoIsolate;
  });

  setUp(() async {
    await DatabaseHelper.instance.resetForTest(
      databasePath: inMemoryDatabasePath,
    );
    dao = ProdukDao();
  });

  tearDown(() async {
    await DatabaseHelper.instance.resetForTest();
  });

  group('ProdukPage', () {
    testWidgets('shows loading indicator while waiting for data', (
      tester,
    ) async {
      final completer = Completer<List<Produk>>();
      final slowDao = _ControlledProdukDao(onGetAll: (_) => completer.future);

      await tester.pumpWidget(_wrapPage(ProdukPage(dao: slowDao)));

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.text('Memuat daftar produk...'), findsOneWidget);

      completer.complete(const []);
      await tester.pumpAndSettle();

      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.text('Belum ada produk'), findsOneWidget);
    });

    testWidgets('shows empty state when database has no products', (
      tester,
    ) async {
      await tester.pumpWidget(_wrapPage(ProdukPage(dao: dao)));
      await tester.pumpAndSettle();

      expect(find.text('Belum ada produk'), findsOneWidget);
      expect(find.textContaining('Daftar produk masih kosong'), findsOneWidget);
    });

    testWidgets(
      'displays product nama, modal, jual, stok and filters via search',
      (tester) async {
        await dao.insert(
          const Produk(
            nama: 'Sepatu Sneakers',
            hargaModal: 120000,
            hargaJual: 210000,
            stok: 7,
          ),
        );
        await dao.insert(
          const Produk(
            nama: 'Tas Selempang',
            hargaModal: 45000,
            hargaJual: 85000,
            stok: 0,
          ),
        );

        await tester.pumpWidget(_wrapPage(ProdukPage(dao: dao)));
        await tester.pumpAndSettle();

        expect(find.text('Sepatu Sneakers'), findsOneWidget);
        expect(find.text('Rp120.000'), findsOneWidget);
        expect(find.text('Rp210.000'), findsOneWidget);
        expect(find.text('Stok: 7'), findsOneWidget);

        expect(find.text('Tas Selempang'), findsOneWidget);
        expect(find.text('Rp45.000'), findsOneWidget);
        expect(find.text('Rp85.000'), findsOneWidget);
        expect(find.text('Stok: 0'), findsOneWidget);

        await tester.enterText(find.byType(TextField), 'sepatu');
        await tester.pumpAndSettle();

        expect(find.text('Sepatu Sneakers'), findsOneWidget);
        expect(find.text('Tas Selempang'), findsNothing);

        await tester.enterText(find.byType(TextField), 'topi');
        await tester.pumpAndSettle();

        expect(find.text('Produk tidak ditemukan'), findsOneWidget);
        expect(find.text('Reset Pencarian'), findsOneWidget);

        await tester.tap(find.text('Reset Pencarian'));
        await tester.pumpAndSettle();

        expect(find.text('Sepatu Sneakers'), findsOneWidget);
        expect(find.text('Tas Selempang'), findsOneWidget);
      },
    );

    testWidgets('shows error state and recovers when retry is tapped', (
      tester,
    ) async {
      var shouldFail = true;
      final flakyDao = _ControlledProdukDao(
        onGetAll: (_) async {
          if (shouldFail) {
            throw Exception('Simulasi error DB');
          }
          return const [
            Produk(
              id: 1,
              nama: 'Produk Pulih',
              hargaModal: 10000,
              hargaJual: 20000,
              stok: 3,
            ),
          ];
        },
      );

      await tester.pumpWidget(_wrapPage(ProdukPage(dao: flakyDao)));
      await tester.pumpAndSettle();

      expect(find.text('Terjadi Kesalahan'), findsOneWidget);
      expect(find.text('Coba Lagi'), findsOneWidget);

      shouldFail = false;
      await tester.tap(find.text('Coba Lagi'));
      await tester.pumpAndSettle();

      expect(find.text('Produk Pulih'), findsOneWidget);
    });

    testWidgets('validates form, adds product, and refreshes list on return', (
      tester,
    ) async {
      await tester.pumpWidget(_wrapPage(ProdukPage(dao: dao)));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('produk_add_fab')));
      await tester.pumpAndSettle();

      expect(find.text('Tambah Produk'), findsOneWidget);

      // Submit empty form.
      await tester.tap(find.byKey(const Key('produk_submit_button')));
      await tester.pumpAndSettle();

      expect(find.text('Nama produk wajib diisi'), findsOneWidget);
      expect(find.text('Harga modal wajib diisi'), findsOneWidget);
      expect(find.text('Harga jual wajib diisi'), findsOneWidget);
      expect(find.text('Stok wajib diisi'), findsOneWidget);

      // Enter invalid values: negative modal, zero jual, negative stok.
      await tester.enterText(
        find.byKey(const Key('produk_nama_field')),
        'Kemeja Batik',
      );
      await tester.enterText(
        find.byKey(const Key('produk_harga_modal_field')),
        '-100',
      );
      await tester.enterText(
        find.byKey(const Key('produk_harga_jual_field')),
        '0',
      );
      await tester.enterText(find.byKey(const Key('produk_stok_field')), '-5');
      await tester.tap(find.byKey(const Key('produk_submit_button')));
      await tester.pumpAndSettle();

      expect(find.text('Harga modal tidak boleh negatif'), findsOneWidget);
      expect(find.text('Harga jual harus lebih dari 0'), findsOneWidget);
      expect(find.text('Stok tidak boleh negatif'), findsOneWidget);

      // Enter non-numeric text.
      await tester.enterText(
        find.byKey(const Key('produk_harga_modal_field')),
        'abc',
      );
      await tester.tap(find.byKey(const Key('produk_submit_button')));
      await tester.pumpAndSettle();
      expect(find.text('Harga modal harus berupa angka bulat'), findsOneWidget);

      // Enter valid data and submit.
      await tester.enterText(
        find.byKey(const Key('produk_harga_modal_field')),
        '70000',
      );
      await tester.enterText(
        find.byKey(const Key('produk_harga_jual_field')),
        '125000',
      );
      await tester.enterText(find.byKey(const Key('produk_stok_field')), '15');
      await tester.tap(find.byKey(const Key('produk_submit_button')));
      await tester.pumpAndSettle();

      // Automatically returned and refreshed list.
      expect(find.text('Kemeja Batik'), findsOneWidget);
      expect(find.text('Rp70.000'), findsOneWidget);
      expect(find.text('Rp125.000'), findsOneWidget);
      expect(find.text('Stok: 15'), findsOneWidget);
    });

    testWidgets('edits existing product and refreshes list on return', (
      tester,
    ) async {
      await dao.insert(
        const Produk(
          nama: 'Celana Chino',
          hargaModal: 80000,
          hargaJual: 130000,
          stok: 8,
        ),
      );

      await tester.pumpWidget(_wrapPage(ProdukPage(dao: dao)));
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Edit produk'));
      await tester.pumpAndSettle();

      expect(find.text('Edit Produk'), findsOneWidget);

      await tester.enterText(
        find.byKey(const Key('produk_nama_field')),
        'Celana Chino Slim',
      );
      await tester.enterText(
        find.byKey(const Key('produk_harga_jual_field')),
        '145000',
      );
      await tester.enterText(find.byKey(const Key('produk_stok_field')), '12');

      await tester.tap(find.byKey(const Key('produk_submit_button')));
      await tester.pumpAndSettle();

      expect(find.text('Celana Chino Slim'), findsOneWidget);
      expect(find.text('Rp145.000'), findsOneWidget);
      expect(find.text('Stok: 12'), findsOneWidget);
    });

    testWidgets('deletes product without history after confirmation dialog', (
      tester,
    ) async {
      await dao.insert(
        const Produk(
          nama: 'Topi Baseball',
          hargaModal: 15000,
          hargaJual: 35000,
          stok: 4,
        ),
      );

      await tester.pumpWidget(_wrapPage(ProdukPage(dao: dao)));
      await tester.pumpAndSettle();

      // Open dialog and cancel first.
      await tester.tap(find.byTooltip('Hapus produk'));
      await tester.pumpAndSettle();

      expect(find.text('Hapus Produk'), findsOneWidget);
      await tester.tap(find.text('Batal'));
      await tester.pumpAndSettle();

      expect(find.text('Topi Baseball'), findsOneWidget);

      // Open dialog and confirm deletion.
      await tester.tap(find.byTooltip('Hapus produk'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Hapus'));
      await tester.pumpAndSettle();

      expect(find.text('Topi Baseball'), findsNothing);
      expect(find.text('Belum ada produk'), findsOneWidget);
    });

    testWidgets('rejects deleting product that has order history', (
      tester,
    ) async {
      final produkId = await dao.insert(
        const Produk(
          nama: 'Jaket Parka',
          hargaModal: 90000,
          hargaJual: 165000,
          stok: 5,
        ),
      );

      final db = await DatabaseHelper.instance.database;
      await db.insert('pesanan', {
        'produk_id': produkId,
        'jumlah': 1,
        'marketplace': 'Shopee',
        'harga_modal_snapshot': 90000,
        'harga_jual_snapshot': 165000,
        'tanggal_pesan': '2026-12-13',
        'tanggal_selesai': null,
        'status': 'Dikemas',
      });

      await tester.pumpWidget(_wrapPage(ProdukPage(dao: dao)));
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Hapus produk'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Hapus'));
      await tester.pumpAndSettle();

      expect(
        find.text(
          'Produk tidak dapat dihapus karena sudah memiliki riwayat pesanan.',
        ),
        findsOneWidget,
      );
      expect(find.text('Jaket Parka'), findsOneWidget);
      expect(await dao.getById(produkId), isNotNull);
    });

    testWidgets('prevents double submit while saving in ProdukFormPage', (
      tester,
    ) async {
      final completer = Completer<int>();
      var insertCount = 0;
      final slowInsertDao = _ControlledProdukDao(
        onInsert: (_) {
          insertCount++;
          return completer.future;
        },
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: ProdukFormPage(dao: slowInsertDao),
        ),
      );

      await tester.enterText(
        find.byKey(const Key('produk_nama_field')),
        'Kaos Polo',
      );
      await tester.enterText(
        find.byKey(const Key('produk_harga_modal_field')),
        '40000',
      );
      await tester.enterText(
        find.byKey(const Key('produk_harga_jual_field')),
        '75000',
      );
      await tester.enterText(find.byKey(const Key('produk_stok_field')), '10');

      final submitFinder = find.byKey(const Key('produk_submit_button'));
      await tester.tap(submitFinder);
      await tester.pump();

      final button = tester.widget<FilledButton>(submitFinder);
      expect(button.onPressed, isNull);
      expect(find.text('Menyimpan...'), findsOneWidget);

      await tester.tap(submitFinder, warnIfMissed: false);
      await tester.pump();
      expect(insertCount, 1);

      completer.complete(1);
      await tester.pumpAndSettle();
    });

    testWidgets(
      'renders long product text without overflow on compact viewport',
      (tester) async {
        tester.view.physicalSize = const Size(320, 480);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await dao.insert(
          const Produk(
            nama:
                'Jaket Parasut Outdoor Anti Air Premium Limited Edition Warna Navy',
            hargaModal: 1250000,
            hargaJual: 2450000,
            stok: 999,
          ),
        );

        await tester.pumpWidget(_wrapPage(ProdukPage(dao: dao)));
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.text('Stok: 999'), findsOneWidget);
      },
    );
  });
}

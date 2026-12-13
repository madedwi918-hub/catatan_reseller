import 'dart:async';

import 'package:catatan_reseller/database/database_helper.dart';
import 'package:catatan_reseller/database/produk_dao.dart';
import 'package:catatan_reseller/models/produk.dart';
import 'package:catatan_reseller/pages/produk_page.dart';
import 'package:catatan_reseller/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class _ControlledProdukDao extends ProdukDao {
  _ControlledProdukDao({required this.onGetAll});

  final Future<List<Produk>> Function(String? query) onGetAll;

  @override
  Future<List<Produk>> getAll({String? query}) => onGetAll(query);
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

        // Search matching one product.
        await tester.enterText(find.byType(TextField), 'sepatu');
        await tester.pumpAndSettle();

        expect(find.text('Sepatu Sneakers'), findsOneWidget);
        expect(find.text('Tas Selempang'), findsNothing);

        // Search with no match shows search empty state and reset button.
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

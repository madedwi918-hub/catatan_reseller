import 'dart:async';

import 'package:catatan_reseller/database/database_helper.dart';
import 'package:catatan_reseller/database/pesanan_dao.dart';
import 'package:catatan_reseller/database/produk_dao.dart';
import 'package:catatan_reseller/models/pesanan.dart';
import 'package:catatan_reseller/models/produk.dart';
import 'package:catatan_reseller/pages/pesanan_detail_page.dart';
import 'package:catatan_reseller/pages/pesanan_form_page.dart';
import 'package:catatan_reseller/pages/pesanan_page.dart';
import 'package:catatan_reseller/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class _SlowPesananDao extends PesananDao {
  _SlowPesananDao(this.onCreate);

  final Future<int> Function() onCreate;

  @override
  Future<int> createPesanan({
    required int produkId,
    required int jumlah,
    required String marketplace,
    String? tanggalPesan,
    Future<void> Function(Transaction txn)? beforeInsertHook,
  }) {
    return onCreate();
  }
}

Widget _wrapPage(Widget child) {
  return MaterialApp(
    theme: AppTheme.lightTheme,
    home: Scaffold(body: child),
  );
}

void main() {
  late ProdukDao produkDao;
  late PesananDao pesananDao;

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
  });

  tearDown(() async {
    await DatabaseHelper.instance.resetForTest();
  });

  group('Pesanan O2 UI', () {
    testWidgets('shows empty state when there are no orders', (tester) async {
      await tester.pumpWidget(
        _wrapPage(PesananPage(pesananDao: pesananDao, produkDao: produkDao)),
      );
      await tester.pumpAndSettle();

      expect(find.text('Belum ada pesanan'), findsOneWidget);
    });

    testWidgets(
      'validates stock, previews fee/profit, creates order 3 of 5 -> stock 2, and opens detail',
      (tester) async {
        final produkId = await produkDao.insert(
          const Produk(
            nama: 'Kaos Polos',
            hargaModal: 30000,
            hargaJual: 50000,
            stok: 5,
          ),
        );

        await tester.pumpWidget(
          _wrapPage(PesananPage(pesananDao: pesananDao, produkDao: produkDao)),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('pesanan_add_fab')));
        await tester.pumpAndSettle();

        expect(find.text('Catat Pesanan'), findsOneWidget);

        // Submit empty -> validation errors.
        await tester.ensureVisible(
          find.byKey(const Key('pesanan_submit_button')),
        );
        await tester.tap(find.byKey(const Key('pesanan_submit_button')));
        await tester.pumpAndSettle();

        expect(find.text('Produk wajib dipilih'), findsOneWidget);
        expect(find.text('Nama marketplace wajib diisi'), findsOneWidget);

        // Select product from dropdown.
        await tester.tap(find.byKey(const Key('pesanan_produk_dropdown')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Kaos Polos (Stok: 5)').last);
        await tester.pumpAndSettle();

        // Enter 0 -> rejected.
        await tester.enterText(
          find.byKey(const Key('pesanan_jumlah_field')),
          '0',
        );
        await tester.ensureVisible(
          find.byKey(const Key('pesanan_submit_button')),
        );
        await tester.tap(find.byKey(const Key('pesanan_submit_button')));
        await tester.pumpAndSettle();
        expect(find.text('Jumlah harus lebih dari 0'), findsOneWidget);

        // Enter 6 (> stok 5) -> rejected.
        await tester.enterText(
          find.byKey(const Key('pesanan_jumlah_field')),
          '6',
        );
        await tester.ensureVisible(
          find.byKey(const Key('pesanan_submit_button')),
        );
        await tester.tap(find.byKey(const Key('pesanan_submit_button')));
        await tester.pumpAndSettle();
        expect(find.text('Jumlah melebihi stok tersedia (5)'), findsOneWidget);

        // Enter 3 -> check real-time estimation.
        await tester.enterText(
          find.byKey(const Key('pesanan_jumlah_field')),
          '3',
        );
        await tester.pumpAndSettle();

        expect(find.text('Rp150.000'), findsOneWidget);
        expect(find.text('Rp90.000'), findsOneWidget);
        expect(find.text('Rp8.500'), findsOneWidget);
        expect(find.text('Rp51.500'), findsOneWidget);

        // Pick Shopee chip and submit.
        await tester.tap(find.widgetWithText(ChoiceChip, 'Shopee'));
        await tester.pumpAndSettle();
        await tester.ensureVisible(
          find.byKey(const Key('pesanan_submit_button')),
        );
        await tester.tap(find.byKey(const Key('pesanan_submit_button')));
        await tester.pumpAndSettle();

        // Verify list refreshed and stock decreased to 2.
        expect(find.text('Kaos Polos'), findsOneWidget);
        expect(find.text('Rp150.000'), findsOneWidget);
        expect(find.text('Rp51.500'), findsOneWidget);
        expect((await produkDao.getById(produkId))!.stok, 2);

        // Update master product price; detail must still show snapshot prices.
        final master = await produkDao.getById(produkId);
        await produkDao.update(
          master!.copyWith(hargaModal: 40000, hargaJual: 99000),
        );

        await tester.tap(find.text('Kaos Polos'));
        await tester.pumpAndSettle();

        expect(find.text('Detail Pesanan'), findsOneWidget);
        expect(find.text('Rp30.000'), findsOneWidget);
        expect(find.text('Rp50.000'), findsOneWidget);
        expect(find.text('Rp150.000'), findsOneWidget);
        expect(find.text('Rp90.000'), findsOneWidget);
        expect(find.text('Rp8.500'), findsOneWidget);
        expect(find.text('Rp51.500'), findsOneWidget);
      },
    );

    testWidgets('filters orders by status chips on PesananPage', (
      tester,
    ) async {
      final produkId = await produkDao.insert(
        const Produk(
          nama: 'Jaket',
          hargaModal: 70000,
          hargaJual: 100000,
          stok: 10,
        ),
      );

      final id1 = await pesananDao.createPesanan(
        produkId: produkId,
        jumlah: 1,
        marketplace: 'Shopee',
      );
      final id2 = await pesananDao.createPesanan(
        produkId: produkId,
        jumlah: 1,
        marketplace: 'Tokopedia',
      );
      await pesananDao.updateStatus(
        pesananId: id2,
        statusBaru: StatusPesanan.dikirim,
      );

      await tester.pumpWidget(
        _wrapPage(PesananPage(pesananDao: pesananDao, produkDao: produkDao)),
      );
      await tester.pumpAndSettle();

      expect(find.textContaining('Shopee'), findsOneWidget);
      expect(find.textContaining('Tokopedia'), findsOneWidget);

      await tester.tap(find.widgetWithText(ChoiceChip, 'Dikirim'));
      await tester.pumpAndSettle();

      expect(find.textContaining('Tokopedia'), findsOneWidget);
      expect(find.textContaining('Shopee'), findsNothing);

      await tester.tap(find.widgetWithText(ChoiceChip, 'Semua'));
      await tester.pumpAndSettle();

      expect(find.textContaining('Shopee'), findsOneWidget);
      expect(find.textContaining('Tokopedia'), findsOneWidget);
      expect(id1, isPositive);
    });

    testWidgets('prevents double submit while saving order', (tester) async {
      await produkDao.insert(
        const Produk(
          nama: 'Topi',
          hargaModal: 10000,
          hargaJual: 25000,
          stok: 5,
        ),
      );

      final completer = Completer<int>();
      var calls = 0;
      final slowDao = _SlowPesananDao(() {
        calls++;
        return completer.future;
      });

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: PesananFormPage(produkDao: produkDao, pesananDao: slowDao),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('pesanan_produk_dropdown')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Topi (Stok: 5)').last);
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('pesanan_marketplace_field')),
        'Shopee',
      );

      final submitFinder = find.byKey(const Key('pesanan_submit_button'));
      await tester.ensureVisible(submitFinder);
      await tester.tap(submitFinder);
      await tester.pump();

      expect(tester.widget<FilledButton>(submitFinder).onPressed, isNull);
      await tester.tap(submitFinder, warnIfMissed: false);
      await tester.pump();
      expect(calls, 1);

      completer.complete(1);
      await tester.pumpAndSettle();
    });

    testWidgets(
      'renders PesananDetailPage without overflow on compact viewport',
      (tester) async {
        tester.view.physicalSize = const Size(320, 480);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final produkId = await produkDao.insert(
          const Produk(
            nama: 'Tas Ransel Anti Air Premium Kapasitas Besar 40L',
            hargaModal: 100000,
            hargaJual: 185000,
            stok: 10,
          ),
        );
        final pesananId = await pesananDao.createPesanan(
          produkId: produkId,
          jumlah: 2,
          marketplace: 'Tokopedia Official Store',
        );

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.lightTheme,
            home: PesananDetailPage(
              pesananId: pesananId,
              pesananDao: pesananDao,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.text('Detail Pesanan'), findsOneWidget);
      },
    );
  });
}

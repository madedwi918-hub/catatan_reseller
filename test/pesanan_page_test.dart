import 'dart:async';

import 'package:catatan_reseller/database/database_helper.dart';
import 'package:catatan_reseller/database/pesanan_dao.dart';
import 'package:catatan_reseller/database/produk_dao.dart';
import 'package:catatan_reseller/models/pesanan.dart';
import 'package:catatan_reseller/models/produk.dart';
import 'package:catatan_reseller/screens/pesanan_detail_page.dart';
import 'package:catatan_reseller/screens/pesanan_form_page.dart';
import 'package:catatan_reseller/screens/pesanan_page.dart';
import 'package:catatan_reseller/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class _SlowPesananDao extends PesananDao {
  _SlowPesananDao({this.onCreate, this.onUpdateStatus});

  final Future<int> Function()? onCreate;
  final Future<void> Function()? onUpdateStatus;

  @override
  Future<int> createPesanan({
    required int produkId,
    required int jumlah,
    required String marketplace,
    String? tanggalPesan,
    Future<void> Function(Transaction txn)? beforeInsertHook,
  }) {
    if (onCreate != null) return onCreate!();
    return super.createPesanan(
      produkId: produkId,
      jumlah: jumlah,
      marketplace: marketplace,
      tanggalPesan: tanggalPesan,
      beforeInsertHook: beforeInsertHook,
    );
  }

  @override
  Future<void> updateStatus({
    required int pesananId,
    required StatusPesanan statusBaru,
    String? tanggalSelesai,
    Future<void> Function(Transaction txn)? afterStatusUpdateHook,
  }) {
    if (onUpdateStatus != null) return onUpdateStatus!();
    return super.updateStatus(
      pesananId: pesananId,
      statusBaru: statusBaru,
      tanggalSelesai: tanggalSelesai,
      afterStatusUpdateHook: afterStatusUpdateHook,
    );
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
      final slowDao = _SlowPesananDao(
        onCreate: () {
          calls++;
          return completer.future;
        },
      );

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

    testWidgets(
      'O3: transitions status with dialog, returns stock on Retur, and refreshes PesananPage filter',
      (tester) async {
        final produkId = await produkDao.insert(
          const Produk(
            nama: 'Kemeja Oxford',
            hargaModal: 60000,
            hargaJual: 100000,
            stok: 5,
          ),
        );
        await pesananDao.createPesanan(
          produkId: produkId,
          jumlah: 3,
          marketplace: 'Shopee',
          tanggalPesan: '2026-12-10',
        );
        expect((await produkDao.getById(produkId))!.stok, 2);

        await tester.pumpWidget(
          _wrapPage(PesananPage(pesananDao: pesananDao, produkDao: produkDao)),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('Kemeja Oxford'));
        await tester.pumpAndSettle();

        // Cancel dialog -> status stays Dikemas.
        await tester.ensureVisible(
          find.byKey(const Key('status_action_dikirim')),
        );
        await tester.tap(find.byKey(const Key('status_action_dikirim')));
        await tester.pumpAndSettle();
        expect(find.text('Konfirmasi Ubah Status'), findsOneWidget);
        await tester.tap(find.text('Batal'));
        await tester.pumpAndSettle();
        expect(find.text('Dikemas'), findsOneWidget);

        // Confirm Dikemas -> Dikirim.
        await tester.tap(find.byKey(const Key('status_action_dikirim')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Konfirmasi'));
        await tester.pumpAndSettle();
        expect(find.text('Dikirim'), findsOneWidget);

        // Confirm Dikirim -> Selesai.
        await tester.ensureVisible(
          find.byKey(const Key('status_action_selesai')),
        );
        await tester.tap(find.byKey(const Key('status_action_selesai')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Konfirmasi'));
        await tester.pumpAndSettle();
        expect(find.text('Selesai'), findsOneWidget);

        // Confirm Retur from Selesai -> stock returns to 5, laba Rp0, terminal state.
        await tester.ensureVisible(
          find.byKey(const Key('status_action_retur')),
        );
        await tester.tap(find.byKey(const Key('status_action_retur')));
        await tester.pumpAndSettle();
        expect(find.text('Konfirmasi Retur Pesanan'), findsOneWidget);
        await tester.tap(find.text('Ya, Retur'));
        await tester.pumpAndSettle();

        expect(find.text('Retur'), findsOneWidget);
        expect(find.text('Rp0'), findsOneWidget);
        expect(find.byKey(const Key('status_action_retur')), findsNothing);
        expect(
          find.textContaining('Status Retur bersifat final'),
          findsOneWidget,
        );
        expect((await produkDao.getById(produkId))!.stok, 5);

        // Navigate back to PesananPage -> refreshes automatically.
        await tester.pageBack();
        await tester.pumpAndSettle();

        await tester.tap(find.widgetWithText(ChoiceChip, 'Selesai'));
        await tester.pumpAndSettle();
        expect(find.text('Kemeja Oxford'), findsNothing);

        await tester.tap(find.widgetWithText(ChoiceChip, 'Retur'));
        await tester.pumpAndSettle();
        expect(find.text('Kemeja Oxford'), findsOneWidget);
        expect(find.text('Rp0'), findsOneWidget);
      },
    );

    testWidgets(
      'O3: prevents double submit while updating status on PesananDetailPage',
      (tester) async {
        final produkId = await produkDao.insert(
          const Produk(
            nama: 'Dompet Kulit',
            hargaModal: 40000,
            hargaJual: 80000,
            stok: 5,
          ),
        );
        final pesananId = await pesananDao.createPesanan(
          produkId: produkId,
          jumlah: 1,
          marketplace: 'Shopee',
        );

        final completer = Completer<void>();
        var updateCalls = 0;
        final slowDao = _SlowPesananDao(
          onUpdateStatus: () {
            updateCalls++;
            return completer.future;
          },
        );

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.lightTheme,
            home: PesananDetailPage(pesananId: pesananId, pesananDao: slowDao),
          ),
        );
        await tester.pumpAndSettle();

        final buttonFinder = find.byKey(const Key('status_action_dikirim'));
        await tester.ensureVisible(buttonFinder);
        await tester.tap(buttonFinder);
        await tester.pumpAndSettle();

        await tester.tap(find.text('Konfirmasi'));
        await tester.pump();

        expect(
          tester.widget<ButtonStyleButton>(buttonFinder).onPressed,
          isNull,
        );
        await tester.tap(buttonFinder, warnIfMissed: false);
        await tester.pump();
        expect(updateCalls, 1);

        completer.complete();
        await tester.pumpAndSettle();
      },
    );

    testWidgets(
      'R1: displays exact breakdown for standard, rounding, and negative profit cases on PesananDetailPage',
      (tester) async {
        // Case 1: jual 1 x 100000, modal 70000 -> biaya 6000, laba 24000
        final p1 = await produkDao.insert(
          const Produk(
            nama: 'Produk R1 Standar',
            hargaModal: 70000,
            hargaJual: 100000,
            stok: 5,
          ),
        );
        final o1 = await pesananDao.createPesanan(
          produkId: p1,
          jumlah: 1,
          marketplace: 'Shopee',
        );

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.lightTheme,
            home: PesananDetailPage(pesananId: o1, pesananDao: pesananDao),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.descendant(
            of: find.byKey(const Key('detail_total_jual')),
            matching: find.text('Rp100.000'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: find.byKey(const Key('detail_total_modal')),
            matching: find.text('Rp70.000'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: find.byKey(const Key('detail_biaya_platform')),
            matching: find.text('Rp6.000'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: find.byKey(const Key('detail_laba_bersih')),
            matching: find.text('Rp24.000'),
          ),
          findsOneWidget,
        );

        // Case 2: rounding & negative profit: jual 1 x 1010, modal 0 -> biaya 1051, laba -41
        final p2 = await produkDao.insert(
          const Produk(
            nama: 'Produk R1 Pembulatan & Rugi',
            hargaModal: 0,
            hargaJual: 1010,
            stok: 5,
          ),
        );
        final o2 = await pesananDao.createPesanan(
          produkId: p2,
          jumlah: 1,
          marketplace: 'Tokopedia',
        );

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.lightTheme,
            home: PesananDetailPage(pesananId: o2, pesananDao: pesananDao),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.descendant(
            of: find.byKey(const Key('detail_total_jual')),
            matching: find.text('Rp1.010'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: find.byKey(const Key('detail_total_modal')),
            matching: find.text('Rp0'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: find.byKey(const Key('detail_biaya_platform')),
            matching: find.text('Rp1.051'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: find.byKey(const Key('detail_laba_bersih')),
            matching: find.text('-Rp41'),
          ),
          findsOneWidget,
        );
        expect(
          find.textContaining('Laba bernilai negatif (rugi)'),
          findsOneWidget,
        );
      },
    );
  });
}

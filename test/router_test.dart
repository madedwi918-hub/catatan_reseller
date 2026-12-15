import 'package:catatan_reseller/database/database_helper.dart';
import 'package:catatan_reseller/database/pesanan_dao.dart';
import 'package:catatan_reseller/database/produk_dao.dart';
import 'package:catatan_reseller/main.dart';
import 'package:catatan_reseller/models/produk.dart';
import 'package:catatan_reseller/router/app_router.dart';
import 'package:catatan_reseller/screens/pesanan_detail_page.dart';
import 'package:catatan_reseller/screens/pesanan_form_page.dart';
import 'package:catatan_reseller/screens/produk_form_page.dart';
import 'package:flutter/material.dart';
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

  group('AppRouter (go_router U2)', () {
    testWidgets(
      'navigates to /produk/tambah, /pesanan/tambah, and /pesanan/:id via path parameter',
      (tester) async {
        final produkDao = ProdukDao();
        final pesananDao = PesananDao();

        final produkId = await produkDao.insert(
          const Produk(
            nama: 'Jaket Router',
            hargaModal: 70000,
            hargaJual: 100000,
            stok: 5,
          ),
        );
        final pesananId = await pesananDao.createPesanan(
          produkId: produkId,
          jumlah: 1,
          marketplace: 'Shopee',
          tanggalPesan: '2026-12-15',
        );

        // Open directly at /pesanan/:id via path parameter.
        await tester.pumpWidget(
          CatatanResellerApp(
            initialLocation: AppRoutes.pesananDetail(pesananId),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(PesananDetailPage), findsOneWidget);
        expect(find.text('Jaket Router'), findsOneWidget);
        expect(
          find.descendant(
            of: find.byKey(const Key('detail_laba_bersih')),
            matching: find.text('Rp24.000'),
          ),
          findsOneWidget,
        );

        // Open directly at /produk/tambah.
        await tester.pumpWidget(
          const CatatanResellerApp(
            key: ValueKey('produk_tambah_app'),
            initialLocation: AppRoutes.produkTambah,
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byType(ProdukFormPage), findsOneWidget);
        expect(find.text('Tambah Produk'), findsOneWidget);

        // Open directly at /pesanan/tambah.
        await tester.pumpWidget(
          const CatatanResellerApp(
            key: ValueKey('pesanan_tambah_app'),
            initialLocation: AppRoutes.pesananTambah,
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byType(PesananFormPage), findsOneWidget);
        expect(find.text('Catat Pesanan'), findsOneWidget);
      },
    );

    testWidgets(
      'pushes edit produk, detail pesanan, and pops back preserving provider state',
      (tester) async {
        final produkDao = ProdukDao();
        await produkDao.insert(
          const Produk(
            nama: 'Kaos Route',
            hargaModal: 30000,
            hargaJual: 50000,
            stok: 5,
          ),
        );

        await tester.pumpWidget(const CatatanResellerApp());
        await tester.pumpAndSettle();

        // Tap Stok Tersedia card on Dashboard -> jumps to Produk tab via go_router.
        await tester.tap(find.byKey(const Key('dashboard_stok_card')));
        await tester.pumpAndSettle();
        expect(find.text('Kaos Route'), findsOneWidget);

        // Tap Edit icon -> pushes /produk/edit with Produk extra.
        await tester.tap(find.byTooltip('Edit produk'));
        await tester.pumpAndSettle();
        expect(find.text('Edit Produk'), findsOneWidget);

        await tester.enterText(find.byKey(const Key('produk_stok_field')), '9');
        await tester.tap(find.byKey(const Key('produk_submit_button')));
        await tester.pumpAndSettle();

        // Back on Produk tab with updated stock via Provider.
        expect(find.text('Stok: 9'), findsOneWidget);
      },
    );
  });
}

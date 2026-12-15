import 'package:catatan_reseller/database/database_helper.dart';
import 'package:catatan_reseller/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  Future<void> clearDatabase() async {
    final db = await DatabaseHelper.instance.database;
    await db.delete(DatabaseHelper.tablePesanan);
    await db.delete(DatabaseHelper.tableProduk);
  }

  Future<void> tapTab(WidgetTester tester, String label) async {
    ScaffoldMessenger.of(
      tester.element(find.byType(Scaffold).first),
    ).clearSnackBars();
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text(label),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> dismissKeyboard(WidgetTester tester) async {
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
  }

  testWidgets(
    'Alur integrasi penuh: produk, pesanan, biaya/laba, status, laporan, dan retur',
    (tester) async {
      await clearDatabase();

      await tester.pumpWidget(const CatatanResellerApp());
      await tester.pumpAndSettle();

      // 1. Tambah produk "Produk Integrasi" modal 70000, jual 100000, stok 5.
      await tapTab(tester, 'Produk');
      await tester.tap(find.byKey(const Key('produk_add_fab')));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('produk_nama_field')),
        'Produk Integrasi',
      );
      await tester.enterText(
        find.byKey(const Key('produk_harga_modal_field')),
        '70000',
      );
      await tester.enterText(
        find.byKey(const Key('produk_harga_jual_field')),
        '100000',
      );
      await tester.enterText(find.byKey(const Key('produk_stok_field')), '5');
      await dismissKeyboard(tester);

      final produkSubmit = find.byKey(const Key('produk_submit_button'));
      await tester.ensureVisible(produkSubmit);
      await tester.tap(produkSubmit);
      await tester.pumpAndSettle();

      expect(find.text('Produk Integrasi'), findsOneWidget);
      expect(find.text('Stok: 5'), findsOneWidget);

      // 2. Buat pesanan 3 unit, marketplace Shopee.
      await tapTab(tester, 'Pesanan');
      await tester.tap(find.byKey(const Key('pesanan_add_fab')));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('pesanan_produk_dropdown')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Produk Integrasi (Stok: 5)').last);
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('pesanan_jumlah_field')),
        '3',
      );
      await tester.tap(find.widgetWithText(ChoiceChip, 'Shopee'));
      await dismissKeyboard(tester);

      final pesananSubmit = find.byKey(const Key('pesanan_submit_button'));
      await tester.ensureVisible(pesananSubmit);
      await tester.tap(pesananSubmit);
      await tester.pumpAndSettle();

      // 3. Verifikasi stok sisa 2 di tab Produk.
      await tapTab(tester, 'Produk');
      expect(find.text('Stok: 2'), findsOneWidget);

      // Verifikasi rincian biaya Rp16.000 dan laba Rp74.000 di Detail Pesanan.
      await tapTab(tester, 'Pesanan');
      await tester.tap(find.text('Produk Integrasi').first);
      await tester.pumpAndSettle();

      expect(
        find.descendant(
          of: find.byKey(const Key('detail_total_jual')),
          matching: find.text('Rp300.000'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('detail_total_modal')),
          matching: find.text('Rp210.000'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('detail_biaya_platform')),
          matching: find.text('Rp16.000'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('detail_laba_bersih')),
          matching: find.text('Rp74.000'),
        ),
        findsOneWidget,
      );

      // 4. Ubah status Dikemas -> Dikirim -> Selesai dengan dialog konfirmasi.
      final kirimBtn = find.byKey(const Key('status_action_dikirim'));
      await tester.ensureVisible(kirimBtn);
      await tester.tap(kirimBtn);
      await tester.pumpAndSettle();
      expect(find.text('Konfirmasi Ubah Status'), findsOneWidget);
      await tester.tap(find.text('Konfirmasi'));
      await tester.pumpAndSettle();
      expect(find.text('Dikirim'), findsOneWidget);

      final selesaiBtn = find.byKey(const Key('status_action_selesai'));
      await tester.ensureVisible(selesaiBtn);
      await tester.tap(selesaiBtn);
      await tester.pumpAndSettle();
      expect(find.text('Konfirmasi Ubah Status'), findsOneWidget);
      await tester.tap(find.text('Konfirmasi'));
      await tester.pumpAndSettle();
      expect(find.text('Selesai'), findsOneWidget);

      await tester.pageBack();
      await tester.pumpAndSettle();

      // 5. Verifikasi pesanan Selesai muncul di laporan bulan ini.
      await tapTab(tester, 'Laporan');
      final labaLaporan = tester.widget<Text>(
        find.byKey(const Key('laporan_laba_bersih_value')),
      );
      expect(labaLaporan.data, 'Rp74.000');
      expect(find.text('Produk Integrasi'), findsOneWidget);
      expect(find.text('3 unit'), findsOneWidget);

      // 6. Buat pesanan 2 unit lalu Retur -> stok kembali ke 2 dan laba Rp0.
      await tapTab(tester, 'Pesanan');
      await tester.tap(find.byKey(const Key('pesanan_add_fab')));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('pesanan_produk_dropdown')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Produk Integrasi (Stok: 2)').last);
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('pesanan_jumlah_field')),
        '2',
      );
      await tester.tap(find.widgetWithText(ChoiceChip, 'Shopee'));
      await dismissKeyboard(tester);

      await tester.ensureVisible(pesananSubmit);
      await tester.tap(pesananSubmit);
      await tester.pumpAndSettle();

      // Pastikan stok sempat menjadi 0 sebelum retur.
      await tapTab(tester, 'Produk');
      expect(find.text('Stok: 0'), findsOneWidget);

      // Buka pesanan 2 unit (filter Dikemas) lalu lakukan Retur.
      await tapTab(tester, 'Pesanan');
      await tester.tap(find.widgetWithText(ChoiceChip, 'Dikemas'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Produk Integrasi').first);
      await tester.pumpAndSettle();

      final returBtn = find.byKey(const Key('status_action_retur'));
      await tester.ensureVisible(returBtn);
      await tester.tap(returBtn);
      await tester.pumpAndSettle();
      expect(find.text('Konfirmasi Retur Pesanan'), findsOneWidget);
      await tester.tap(find.text('Ya, Retur'));
      await tester.pumpAndSettle();

      // 7. Verifikasi laba Rp0 dan retur kedua tidak tersedia.
      expect(find.text('Retur'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(const Key('detail_laba_bersih')),
          matching: find.text('Rp0'),
        ),
        findsOneWidget,
      );
      expect(find.byKey(const Key('status_action_retur')), findsNothing);
      expect(
        find.textContaining('Status Retur bersifat final'),
        findsOneWidget,
      );

      // Kembali dan pastikan stok kembali ke 2 di tab Produk.
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tapTab(tester, 'Produk');
      expect(find.text('Stok: 2'), findsOneWidget);
    },
  );
}

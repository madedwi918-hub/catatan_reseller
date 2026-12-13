import 'package:catatan_reseller/database/database_helper.dart';
import 'package:catatan_reseller/main.dart';
import 'package:catatan_reseller/pages/dashboard_page.dart';
import 'package:catatan_reseller/pages/laporan_page.dart';
import 'package:catatan_reseller/pages/pesanan_page.dart';
import 'package:catatan_reseller/pages/produk_page.dart';
import 'package:catatan_reseller/theme/app_theme.dart';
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

  group('AppTheme', () {
    test('uses Material 3 and required color tokens', () {
      final theme = AppTheme.lightTheme;

      expect(theme.useMaterial3, isTrue);
      expect(theme.colorScheme.primary, const Color(0xFF2563EB));
      expect(theme.scaffoldBackgroundColor, const Color(0xFFF8FAFC));
      expect(theme.colorScheme.surface, const Color(0xFFFFFFFF));
      expect(theme.colorScheme.onSurface, const Color(0xFF0F172A));
      expect(theme.appBarTheme.backgroundColor, const Color(0xFF2563EB));
      expect(theme.appBarTheme.foregroundColor, Colors.white);
      expect(theme.appBarTheme.titleTextStyle?.color, Colors.white);
    });
  });

  group('MainNavigationPage', () {
    testWidgets('displays four tabs and switches views cleanly', (
      tester,
    ) async {
      await tester.pumpWidget(const CatatanResellerApp());
      await tester.pumpAndSettle();

      expect(find.byType(NavigationBar), findsOneWidget);
      expect(find.byType(NavigationDestination), findsNWidgets(4));

      // Initial tab is Dashboard.
      expect(
        find.descendant(
          of: find.byType(AppBar),
          matching: find.text('Dashboard'),
        ),
        findsOneWidget,
      );
      expect(find.byType(DashboardPage), findsOneWidget);
      expect(find.textContaining('Ringkasan stok tersedia'), findsOneWidget);

      // Switch to Produk tab.
      await tester.tap(
        find.descendant(
          of: find.byType(NavigationBar),
          matching: find.text('Produk'),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.descendant(of: find.byType(AppBar), matching: find.text('Produk')),
        findsOneWidget,
      );
      expect(find.byType(ProdukPage), findsOneWidget);
      expect(find.text('Belum ada produk'), findsOneWidget);

      // Switch to Pesanan tab.
      await tester.tap(
        find.descendant(
          of: find.byType(NavigationBar),
          matching: find.text('Pesanan'),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.descendant(
          of: find.byType(AppBar),
          matching: find.text('Pesanan'),
        ),
        findsOneWidget,
      );
      expect(find.byType(PesananPage), findsOneWidget);
      expect(
        find.textContaining('Pencatatan pesanan marketplace'),
        findsOneWidget,
      );

      // Switch to Laporan tab.
      await tester.tap(
        find.descendant(
          of: find.byType(NavigationBar),
          matching: find.text('Laporan'),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.descendant(
          of: find.byType(AppBar),
          matching: find.text('Laporan'),
        ),
        findsOneWidget,
      );
      expect(find.byType(LaporanPage), findsOneWidget);
      expect(
        find.textContaining('Laporan laba bersih bulanan'),
        findsOneWidget,
      );
    });

    testWidgets('applies consistent AppBar and Scaffold styling', (
      tester,
    ) async {
      await tester.pumpWidget(const CatatanResellerApp());
      await tester.pumpAndSettle();

      final materialApp = tester.widget<MaterialApp>(find.byType(MaterialApp));
      expect(materialApp.theme?.useMaterial3, isTrue);

      final scaffold = tester.widget<Scaffold>(find.byType(Scaffold));
      final context = tester.element(find.byType(Scaffold));
      expect(
        Theme.of(context).scaffoldBackgroundColor,
        const Color(0xFFF8FAFC),
      );
      expect(
        Theme.of(context).appBarTheme.backgroundColor,
        const Color(0xFF2563EB),
      );
      expect(scaffold.bottomNavigationBar, isA<NavigationBar>());
    });

    testWidgets('renders without overflow on compact viewport', (tester) async {
      tester.view.physicalSize = const Size(320, 480);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(const CatatanResellerApp());
      await tester.pumpAndSettle();

      for (final label in ['Dashboard', 'Produk', 'Pesanan', 'Laporan']) {
        await tester.tap(
          find.descendant(
            of: find.byType(NavigationBar),
            matching: find.text(label),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }
    });
  });
}

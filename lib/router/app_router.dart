import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../models/produk.dart';
import '../screens/dashboard_page.dart';
import '../screens/laporan_page.dart';
import '../screens/main_navigation_page.dart';
import '../screens/pesanan_detail_page.dart';
import '../screens/pesanan_form_page.dart';
import '../screens/pesanan_page.dart';
import '../screens/produk_form_page.dart';
import '../screens/produk_page.dart';

/// Centralized route path constants for [AppRouter].
class AppRoutes {
  AppRoutes._();

  static const String dashboard = '/dashboard';
  static const String produk = '/produk';
  static const String produkTambah = '/produk/tambah';
  static const String produkEdit = '/produk/edit';
  static const String pesanan = '/pesanan';
  static const String pesananTambah = '/pesanan/tambah';
  static const String pesananDetailPattern = '/pesanan/:id';
  static const String laporan = '/laporan';

  static const List<String> tabPaths = [dashboard, produk, pesanan, laporan];

  static String pesananDetail(int id) => '/pesanan/$id';
}

/// Centralized go_router configuration with 4-tab StatefulShellRoute and detail/form routes.
class AppRouter {
  AppRouter._();

  static GoRouter createRouter({String initialLocation = AppRoutes.dashboard}) {
    final rootNavigatorKey = GlobalKey<NavigatorState>();

    return GoRouter(
      navigatorKey: rootNavigatorKey,
      initialLocation: initialLocation,
      routes: [
        StatefulShellRoute.indexedStack(
          builder: (context, state, navigationShell) {
            return MainNavigationPage(navigationShell: navigationShell);
          },
          branches: [
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: AppRoutes.dashboard,
                  builder: (context, state) => const DashboardPage(),
                ),
              ],
            ),
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: AppRoutes.produk,
                  builder: (context, state) => const ProdukPage(),
                ),
              ],
            ),
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: AppRoutes.pesanan,
                  builder: (context, state) => const PesananPage(),
                ),
              ],
            ),
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: AppRoutes.laporan,
                  builder: (context, state) => const LaporanPage(),
                ),
              ],
            ),
          ],
        ),
        GoRoute(
          path: AppRoutes.produkTambah,
          parentNavigatorKey: rootNavigatorKey,
          builder: (context, state) => const ProdukFormPage(),
        ),
        GoRoute(
          path: AppRoutes.produkEdit,
          parentNavigatorKey: rootNavigatorKey,
          builder: (context, state) {
            final extra = state.extra;
            return ProdukFormPage(produk: extra is Produk ? extra : null);
          },
        ),
        GoRoute(
          path: AppRoutes.pesananTambah,
          parentNavigatorKey: rootNavigatorKey,
          builder: (context, state) => const PesananFormPage(),
        ),
        GoRoute(
          path: AppRoutes.pesananDetailPattern,
          parentNavigatorKey: rootNavigatorKey,
          builder: (context, state) {
            final id = int.tryParse(state.pathParameters['id'] ?? '') ?? -1;
            return PesananDetailPage(pesananId: id);
          },
        ),
      ],
    );
  }
}

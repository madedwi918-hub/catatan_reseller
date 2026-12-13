import 'package:flutter/material.dart';

import '../widgets/tab_placeholder_view.dart';

/// Placeholder page for the Laporan tab.
class LaporanPage extends StatelessWidget {
  const LaporanPage({super.key});

  @override
  Widget build(BuildContext context) {
    return const TabPlaceholderView(
      icon: Icons.bar_chart_outlined,
      title: 'Laporan',
      description:
          'Laporan laba bersih bulanan dan daftar produk terlaris akan tampil di sini.',
    );
  }
}

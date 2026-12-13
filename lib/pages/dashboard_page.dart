import 'package:flutter/material.dart';

import '../widgets/tab_placeholder_view.dart';

/// Placeholder page for the Dashboard tab.
class DashboardPage extends StatelessWidget {
  const DashboardPage({super.key});

  @override
  Widget build(BuildContext context) {
    return const TabPlaceholderView(
      icon: Icons.dashboard_outlined,
      title: 'Dashboard',
      description:
          'Ringkasan stok tersedia, pesanan aktif, dan laba bersih bulan ini akan tampil di sini.',
    );
  }
}

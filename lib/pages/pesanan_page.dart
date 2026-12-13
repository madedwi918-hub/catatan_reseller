import 'package:flutter/material.dart';

import '../widgets/tab_placeholder_view.dart';

/// Placeholder page for the Pesanan tab.
class PesananPage extends StatelessWidget {
  const PesananPage({super.key});

  @override
  Widget build(BuildContext context) {
    return const TabPlaceholderView(
      icon: Icons.receipt_long_outlined,
      title: 'Pesanan',
      description:
          'Pencatatan pesanan marketplace dan pelacakan status Dikemas, Dikirim, Selesai, serta Retur akan tampil di sini.',
    );
  }
}

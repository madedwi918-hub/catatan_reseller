import 'package:flutter/material.dart';

import '../widgets/tab_placeholder_view.dart';

/// Placeholder page for the Produk tab.
class ProdukPage extends StatelessWidget {
  const ProdukPage({super.key});

  @override
  Widget build(BuildContext context) {
    return const TabPlaceholderView(
      icon: Icons.inventory_2_outlined,
      title: 'Produk',
      description:
          'Daftar produk, pencarian, stok, serta pengelolaan harga modal dan harga jual akan tampil di sini.',
    );
  }
}

import 'package:flutter/material.dart';

import 'dashboard_page.dart';
import 'laporan_page.dart';
import 'pesanan_page.dart';
import 'produk_page.dart';

/// Root scaffold hosting the four primary navigation tabs.
class MainNavigationPage extends StatefulWidget {
  const MainNavigationPage({super.key});

  @override
  State<MainNavigationPage> createState() => _MainNavigationPageState();
}

class _TabMeta {
  const _TabMeta({
    required this.label,
    required this.icon,
    required this.selectedIcon,
  });

  final String label;
  final IconData icon;
  final IconData selectedIcon;
}

class _MainNavigationPageState extends State<MainNavigationPage> {
  int _selectedIndex = 0;
  final List<int> _tabRefreshSignals = [0, 0, 0, 0];

  static const List<_TabMeta> _tabs = [
    _TabMeta(
      label: 'Dashboard',
      icon: Icons.dashboard_outlined,
      selectedIcon: Icons.dashboard,
    ),
    _TabMeta(
      label: 'Produk',
      icon: Icons.inventory_2_outlined,
      selectedIcon: Icons.inventory_2,
    ),
    _TabMeta(
      label: 'Pesanan',
      icon: Icons.receipt_long_outlined,
      selectedIcon: Icons.receipt_long,
    ),
    _TabMeta(
      label: 'Laporan',
      icon: Icons.bar_chart_outlined,
      selectedIcon: Icons.bar_chart,
    ),
  ];

  void _onDestinationSelected(int index) {
    if (index == _selectedIndex) return;
    setState(() {
      _selectedIndex = index;
      _tabRefreshSignals[index]++;
    });
  }

  @override
  Widget build(BuildContext context) {
    final currentTab = _tabs[_selectedIndex];

    return Scaffold(
      appBar: AppBar(title: Text(currentTab.label)),
      body: IndexedStack(
        index: _selectedIndex,
        children: [
          DashboardPage(
            refreshSignal: _tabRefreshSignals[0],
            onNavigateTab: _onDestinationSelected,
          ),
          ProdukPage(refreshSignal: _tabRefreshSignals[1]),
          PesananPage(refreshSignal: _tabRefreshSignals[2]),
          LaporanPage(refreshSignal: _tabRefreshSignals[3]),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: _onDestinationSelected,
        destinations: _tabs
            .map(
              (tab) => NavigationDestination(
                icon: Icon(tab.icon),
                selectedIcon: Icon(tab.selectedIcon),
                label: tab.label,
              ),
            )
            .toList(growable: false),
      ),
    );
  }
}

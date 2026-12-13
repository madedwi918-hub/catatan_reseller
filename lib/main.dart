import 'package:flutter/material.dart';

import 'pages/main_navigation_page.dart';
import 'theme/app_theme.dart';

void main() {
  runApp(const CatatanResellerApp());
}

/// Root widget for the Catatan Reseller application.
class CatatanResellerApp extends StatelessWidget {
  const CatatanResellerApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Catatan Reseller',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      home: const MainNavigationPage(),
    );
  }
}

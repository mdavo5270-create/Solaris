import 'package:flutter/material.dart';

import 'core/theme/app_theme.dart';
import 'features/wallet/ui/wallet_module.dart';

class SolarisApp extends StatelessWidget {
  const SolarisApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Solaris',
      themeMode: ThemeMode.dark,
      darkTheme: AppTheme.dark,
      home: const WalletModule(),
    );
  }
}

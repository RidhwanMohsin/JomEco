import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'screens/home_shell.dart';
import 'services/app_services.dart';
import 'state/wallet_controller.dart';
import 'theme/app_theme.dart';

class JomChargeApp extends StatelessWidget {
  const JomChargeApp({super.key, required this.services, required this.wallet});

  final AppServices services;
  final WalletController wallet;

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        Provider<AppServices>.value(value: services),
        ChangeNotifierProvider<WalletController>.value(value: wallet),
      ],
      child: MaterialApp(
        title: 'JomCharge',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.dark(),
        darkTheme: AppTheme.dark(),
        themeMode: ThemeMode.dark,
        home: const HomeShell(),
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import '../app/controller.dart';
import '../core/theme.dart';
import 'login_page.dart';
import 'shell.dart';

class SmartKasirApp extends StatelessWidget {
  const SmartKasirApp({super.key, required this.controller});

  final AppController controller;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Kasir Santosa Mandiri',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      locale: const Locale('id'),
      supportedLocales: const [Locale('id')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: ListenableBuilder(
        listenable: controller,
        builder: (context, _) => controller.user == null
            ? LoginPage(
                isDemo: controller.auth.isDemo,
                onLogin: controller.signIn,
              )
            : AppShell(controller: controller),
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart' hide AuthException;

import 'app/controller.dart';
import 'core/env.dart';
import 'data/demo_services.dart';
import 'data/sembast_local_store.dart';
import 'data/supabase_services.dart';
import 'domain/contracts.dart';
import 'platform/database_io.dart'
    if (dart.library.js_interop) 'platform/database_web.dart';
import 'platform/printer_io.dart'
    if (dart.library.js_interop) 'platform/printer_web.dart';
import 'ui/app.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    runApp(SmartKasirApp(controller: await _createController()));
  } catch (e) {
    runApp(MaterialApp(
      home: Scaffold(
        body: Center(child: Text('Aplikasi gagal dibuka:\n$e')),
      ),
    ));
  }
}

Future<AppController> _createController() async {
  // Data demo dan data asli disimpan di database yang berbeda.
  final db = await openAppDatabase(
      Env.hasSupabase ? 'smart_kasir.db' : 'smart_kasir_demo.db');
  final store = SembastLocalStore(db);

  late final AuthService auth;
  late final RemoteGateway gateway;
  late final AiService ai;
  UserAdmin? userAdmin;

  if (Env.hasSupabase) {
    await Supabase.initialize(
        url: Env.supabaseUrl, anonKey: Env.supabaseAnonKey);
    final client = Supabase.instance.client;
    auth = SupabaseAuthService(client, store);
    gateway = SupabaseGateway(client);
    ai = SupabaseAiService(client);
    userAdmin = SupabaseUserAdmin(client);
  } else {
    await store.seed(demoProducts);
    auth = DemoAuthService(store);
    gateway = OfflineGateway();
    ai = UnavailableAiService();
  }

  final controller = AppController(
    store: store,
    auth: auth,
    gateway: gateway,
    ai: ai,
    printer: createPrinter(),
    userAdmin: userAdmin,
  );
  await controller.start();
  return controller;
}

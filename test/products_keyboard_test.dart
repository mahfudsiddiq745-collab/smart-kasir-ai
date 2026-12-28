import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sembast/sembast_memory.dart';
import 'package:smart_kasir_ai/app/controller.dart';
import 'package:smart_kasir_ai/data/demo_services.dart';
import 'package:smart_kasir_ai/data/sembast_local_store.dart';
import 'package:smart_kasir_ai/platform/printer_io.dart';
import 'package:smart_kasir_ai/ui/products_page.dart';

void main() {
  testWidgets('tombol arah memilih dan Enter membuka ubah barang',
      (tester) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    late AppController controller;
    await tester.runAsync(() async {
      final db = await newDatabaseFactoryMemory().openDatabase('barang.db');
      final store = SembastLocalStore(db);
      await store.seed(demoProducts);
      controller = AppController(
        store: store,
        auth: DemoAuthService(store),
        gateway: OfflineGateway(),
        ai: UnavailableAiService(),
        printer: createPrinter(),
      );
      await controller.signIn('pemilik@demo.local', 'demo1234');
      await controller.reload();
    });

    await tester.pumpWidget(
        MaterialApp(home: Scaffold(body: ProductsPage(controller: controller))));
    await tester.pumpAndSettle();

    Future<void> enter() async {
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
    }

    await enter();
    expect(find.text('Ubah barang'), findsNothing);

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pump();
    await enter();
    expect(find.text('Ubah barang'), findsOneWidget);
    expect(find.widgetWithText(TextFormField, controller.products[1].name),
        findsOneWidget);
  });
}

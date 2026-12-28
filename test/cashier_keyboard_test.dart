import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sembast/sembast_memory.dart';
import 'package:smart_kasir_ai/app/controller.dart';
import 'package:smart_kasir_ai/data/demo_services.dart';
import 'package:smart_kasir_ai/data/sembast_local_store.dart';
import 'package:smart_kasir_ai/platform/printer_io.dart';
import 'package:smart_kasir_ai/ui/cashier_page.dart';

void main() {
  testWidgets('tombol arah memilih dan Enter menambah barang', (tester) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    late AppController controller;
    await tester.runAsync(() async {
      final db = await newDatabaseFactoryMemory().openDatabase('kasir.db');
      final store = SembastLocalStore(db);
      await store.seed(demoProducts);
      controller = AppController(
        store: store,
        auth: DemoAuthService(store),
        gateway: OfflineGateway(),
        ai: UnavailableAiService(),
        printer: createPrinter(),
      );
      await controller.reload();
    });

    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: ListenableBuilder(
          listenable: controller,
          builder: (_, __) => CashierPage(controller: controller),
        ),
      ),
    ));
    await tester.pumpAndSettle();

    Future<void> enter() async {
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();
    }

    // Tanpa pilihan, Enter tidak menambah apa pun.
    await enter();
    expect(controller.cart.count, 0);

    // Panah pertama memilih barang pertama, panah kedua pindah ke kanan.
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pump();
    await enter();
    await enter();
    expect(controller.cart.count, 2);
    expect(controller.cart.lines.single.product.id, controller.products[1].id);

    // Mengetik memilih hasil pertama.
    await tester.enterText(find.byType(TextField).first, 'pulpen');
    await tester.pump();
    await enter();
    expect(controller.cart.lines.map((l) => l.product.name),
        contains('Pulpen Hitam'));
    expect(controller.cart.count, 3);
  });
}

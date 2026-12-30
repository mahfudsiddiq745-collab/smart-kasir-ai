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
      await store.seed([
        demoProducts.first.copyWith(barcode: '8991234567890'),
        ...demoProducts.skip(1),
      ]);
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
  
    Future<void> close() async {
      await tester.tap(find.text('Batal'));
      await tester.pumpAndSettle();
    }

    await close();
    final search = find.byType(TextField).first;

    // Scan barcode terdaftar membuka barangnya.
    await tester.enterText(search, '8991234567890');
    await enter();
    expect(find.text('Ubah barang'), findsOneWidget);
    await close();

    // Barcode baru membuka form tambah dengan barcode terisi.
    await tester.enterText(search, '1111111111');
    await enter();
    expect(find.text('Tambah barang'), findsWidgets);
    final barcode = find.widgetWithText(TextFormField, '1111111111');
    expect(barcode, findsOneWidget);

    // Mengganti ke barcode yang sudah ada langsung diberi tahu.
    await tester.enterText(barcode, '8991234567890');
    await tester.pump();
    expect(find.text('Sudah terdaftar: ${demoProducts.first.name}'),
        findsOneWidget);
  });
}

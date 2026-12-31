import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sembast/sembast_memory.dart' hide Finder;
import 'package:smart_kasir_ai/app/controller.dart';
import 'package:smart_kasir_ai/data/demo_services.dart';
import 'package:smart_kasir_ai/data/sembast_local_store.dart';
import 'package:smart_kasir_ai/platform/printer_io.dart';
import 'package:smart_kasir_ai/ui/beep.dart';
import 'package:smart_kasir_ai/ui/cashier_page.dart';

void main() {
  setUp(() => beepEnabled = false);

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

  testWidgets('barcode tak dikenal: tambah barang, Enter membayar',
      (tester) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    late AppController controller;
    await tester.runAsync(() async {
      final db = await newDatabaseFactoryMemory().openDatabase('bayar.db');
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

    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: ListenableBuilder(
          listenable: controller,
          builder: (_, __) => CashierPage(controller: controller),
        ),
      ),
    ));
    await tester.pumpAndSettle();

    // Penyimpanan memakai database, jadi perlu waktu nyata.
    Future<void> settle() async {
      for (var i = 0; i < 5; i++) {
        await tester.pump(const Duration(milliseconds: 100));
        await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 100)));
      }
      await tester.pumpAndSettle();
    }

    Future<void> enter() async {
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await settle();
    }

    Finder field(String label) => find.widgetWithText(TextFormField, label);

    await tester.enterText(find.byType(TextField).first, '8990000000017');
    await enter();
    expect(find.text('8990000000017'), findsOneWidget);
    expect(
        tester.widget<TextFormField>(field('Stok awal')).controller!.text, '1');

    await tester.enterText(field('Nama barang'), 'Penghapus');
    await tester.tap(find.text('Pilih kategori'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(controller.categories.isEmpty
            ? 'ATK'
            : controller.categories.first)
        .last);
    await tester.pumpAndSettle();
    await tester.enterText(field('Harga modal'), '1000');
    await tester.enterText(field('Harga jual'), '2000');
    await tester.tap(find.text('Simpan'));
    await settle();
    expect(controller.cart.lines.single.product.name, 'Penghapus');

    await tester.sendKeyEvent(LogicalKeyboardKey.f8);
    await tester.pumpAndSettle();
    final paid = find.widgetWithText(TextField, 'Uang diterima');

    // Uang kurang atau barcode yang terketik tidak boleh tersimpan.
    await tester.enterText(paid, '1000');
    await enter();
    expect(find.text('Uang masih kurang'), findsOneWidget);
    await tester.enterText(paid, '8990000000017');
    await enter();
    expect(find.text('Periksa jumlah uang'), findsOneWidget);
    expect(controller.cart.count, 1);

    await tester.enterText(paid, '5000');
    await enter();
    expect(find.text('Transaksi tersimpan di perangkat'), findsOneWidget);
    expect(controller.cart.count, 0);

    // Enter berikutnya menutup struk.
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await settle();
    expect(find.text('Transaksi tersimpan di perangkat'), findsNothing);
  });
}

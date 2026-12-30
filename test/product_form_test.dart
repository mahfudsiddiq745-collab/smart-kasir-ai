import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sembast/sembast_memory.dart' hide Finder;
import 'package:smart_kasir_ai/app/controller.dart';
import 'package:smart_kasir_ai/core/theme.dart';
import 'package:smart_kasir_ai/data/demo_services.dart';
import 'package:smart_kasir_ai/data/sembast_local_store.dart';
import 'package:smart_kasir_ai/platform/printer_io.dart';
import 'package:smart_kasir_ai/ui/products_page.dart';

void main() {
  for (final size in const [Size(390, 780), Size(1366, 650)]) {
    testWidgets('form tambah barang terlihat semua di $size', (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      late AppController controller;
      await tester.runAsync(() async {
        final db = await newDatabaseFactoryMemory()
            .openDatabase('form-${size.width}.db');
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
        theme: buildTheme(),
        home: Scaffold(body: ProductsPage(controller: controller)),
      ));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(FloatingActionButton));
      await tester.pumpAndSettle();

      Finder field(String label) => find.widgetWithText(TextFormField, label);
      // Harga modal berada di atas harga jual.
      expect(tester.getTopLeft(field('Harga modal')).dy,
          lessThan(tester.getTopLeft(field('Harga jual')).dy));
      // Semua isian dan tombol ada di dalam layar.
      for (final finder in [
        field('Barcode (wajib)'),
        field('Stok awal'),
        find.text('Simpan'),
      ]) {
        expect(tester.getBottomLeft(finder).dy, lessThanOrEqualTo(size.height));
      }
      expect(tester.getBottomLeft(field('Stok awal')).dy,
          lessThanOrEqualTo(tester.getTopLeft(find.text('Simpan')).dy));

      // Kategori dipilih dari daftar, tanpa mengetik.
      await tester.tap(find.byType(DropdownButtonFormField<String>));
      await tester.pumpAndSettle();
      expect(find.text('+ Kategori baru'), findsWidgets);
      await tester.tap(find.text('Minuman').last);
      await tester.pumpAndSettle();
      expect(
          find.descendant(
              of: find.byType(DropdownButtonFormField<String>),
              matching: find.text('Minuman')),
          findsOneWidget);
    });
  }
}

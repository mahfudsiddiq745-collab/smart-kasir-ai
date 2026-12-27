import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_kasir_ai/ui/f8_shortcut.dart';

void main() {
  testWidgets('F8 hanya bekerja pada halaman paling depan', (tester) async {
    var page = 0;
    var dialog = 0;
    late BuildContext pageContext;
    await tester.pumpWidget(MaterialApp(
      home: F8Shortcut(
        onPressed: () => page++,
        child: Builder(builder: (context) {
          pageContext = context;
          return const Scaffold();
        }),
      ),
    ));

    await tester.sendKeyEvent(LogicalKeyboardKey.f8);
    expect(page, 1);

    showDialog<void>(
      context: pageContext,
      builder: (_) =>
          F8Shortcut(onPressed: () => dialog++, child: const AlertDialog()),
    );
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.f8);
    expect(page, 1);
    expect(dialog, 1);
  });
}

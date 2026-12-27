import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_kasir_ai/domain/contracts.dart';
import 'package:smart_kasir_ai/ui/login_page.dart';

void main() {
  testWidgets('login memeriksa isian dan menampilkan kesalahan',
      (tester) async {
    var calls = 0;
    await tester.pumpWidget(MaterialApp(
      home: LoginPage(
        isDemo: true,
        onLogin: (email, password) async {
          calls++;
          throw AuthException('Email atau kata sandi salah.');
        },
      ),
    ));

    await tester.tap(find.text('MASUK'));
    await tester.pump();
    expect(find.text('Masukkan email yang benar'), findsOneWidget);
    expect(calls, 0);

    await tester.enterText(find.byType(TextFormField).at(0), 'a@b.com');
    await tester.enterText(find.byType(TextFormField).at(1), 'salah');
    await tester.tap(find.text('MASUK'));
    await tester.pumpAndSettle();
    expect(find.text('Email atau kata sandi salah.'), findsOneWidget);
    expect(calls, 1);
  });
}

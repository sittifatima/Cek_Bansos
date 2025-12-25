// test/widget_test.dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:cek_bansos/main.dart'; // pastikan nama package sesuai pubspec

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Header tampil dan tombol Masuk berpindah ke halaman login',
          (WidgetTester tester) async {
        // Build app kamu
        await tester.pumpWidget(const PortalBansosApp());
        await tester.pumpAndSettle();

        // Header dan tombol harus muncul
        expect(find.text('DINAS SOSIAL PARE–PARE'), findsOneWidget);
        expect(find.text('Masuk'), findsOneWidget);

        // Tap tombol "Masuk"
        await tester.tap(find.text('Masuk'));
        await tester.pumpAndSettle();

        // Verifikasi sudah di halaman login (lihat teks di halaman login sekarang)
        expect(find.text('Selamat Datang'), findsOneWidget);
      });
}

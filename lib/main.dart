import 'dart:async';
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:firebase_core/firebase_core.dart';

import 'firebase_options.dart';

import 'home_page.dart';
import 'login_page.dart';
import 'petugas_dashboard_page.dart';
import 'admin_dashboard_page.dart';
import 'atasan_dashboard_page.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  FlutterError.onError = (FlutterErrorDetails details) {
    FlutterError.presentError(details);
    debugPrint('Flutter error: ${details.exceptionAsString()}');
  };

  PlatformDispatcher.instance.onError = (error, stack) {
    debugPrint('Zoned error: $error');
    debugPrint(stack.toString());
    return true;
  };

  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.white,
    statusBarIconBrightness: Brightness.dark,
    statusBarBrightness: Brightness.light,
  ));

  // 🔥 Inisialisasi Firebase dengan config dari firebase_options.dart
  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
  } catch (e, st) {
    debugPrint('Firebase init error: $e');
    debugPrint('$st');
  }

  runApp(const PortalBansosApp());
}

class PortalBansosApp extends StatelessWidget {
  const PortalBansosApp({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = ThemeData(
      useMaterial3: true,
      fontFamily: 'Roboto',
      colorSchemeSeed: const Color(0xFF0E2A47),
      scaffoldBackgroundColor: Colors.white,
      textTheme: const TextTheme(
        titleSmall: TextStyle(fontWeight: FontWeight.w700),
      ),
    );

    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'PortalBansos Parepare',
      theme: theme,
      initialRoute: '/',
      routes: {
        '/': (_) => const HomePage(),
        '/login': (_) => const LoginPage(),

        // ===============================
        // Dashboard PETUGAS (MOBILE)
        // ===============================
        '/petugas': (context) {
          // Ambil argumen dari Navigator.pushNamed / pushReplacementNamed
          final args =
          ModalRoute.of(context)!.settings.arguments as Map<String, dynamic>?;

          final String nama = (args?['nama'] ?? 'Petugas') as String;
          final String username = (args?['username'] ?? '') as String;

          return PetugasDashboardPage(
            nama: nama,
            username: username,
          );
        },

        // ===============================
        // Dashboard ADMIN SISTEM
        // ===============================
        '/admin': (context) {
          final args =
          ModalRoute.of(context)!.settings.arguments as Map<String, dynamic>?;

          final String nama = (args?['nama'] ?? 'Admin Sistem') as String;
          final String username = (args?['username'] ?? 'admin') as String;

          return AdminDashboardPage(
            nama: nama,
            username: username,
          );
        },

        // ===============================
        // Dashboard ATASAN
        // ===============================
        '/atasan': (context) {
          final args =
          ModalRoute.of(context)!.settings.arguments as Map<String, dynamic>?;

          final String nama = (args?['nama'] ?? 'Atasan') as String;
          final String username = (args?['username'] ?? '') as String;

          return AtasanDashboardPage(
            nama: nama,
            username: username,
          );
        },
      },
    );
  }
}

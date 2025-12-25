import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:bcrypt/bcrypt.dart'; // untuk cek password_hash bcrypt

// 🔗 Base URL Realtime Database-mu (bansos-app)
const String rtdbBaseUrl =
    'https://bansos-app-a91b8-default-rtdb.firebaseio.com';

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final TextEditingController _usernameController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();

  bool _obscurePassword = true; // true = password disembunyikan

  @override
  void dispose() {
    _usernameController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  // ========= HELPER REST (GET JSON) =========

  Future<Map<String, dynamic>?> _getJson(String path) async {
    final uri = Uri.parse('$rtdbBaseUrl/$path.json');
    debugPrint('[REST] GET $uri');

    try {
      final resp = await http.get(uri).timeout(const Duration(seconds: 8));

      debugPrint('[REST] GET status=${resp.statusCode}, body=${resp.body}');

      if (resp.statusCode == 200) {
        if (resp.body == 'null') return null;
        return jsonDecode(resp.body) as Map<String, dynamic>;
      } else {
        throw Exception('HTTP ${resp.statusCode}: ${resp.body}');
      }
    } on TimeoutException {
      throw TimeoutException('Timeout saat menghubungi database');
    }
  }

  // ========= LOGIN =========

  Future<void> _handleLogin(BuildContext context) async {
    final usernameInput = _usernameController.text.trim();
    final passwordInput = _passwordController.text.trim();

    debugPrint('[LOGIN] Coba login username="$usernameInput"');

    if (usernameInput.isEmpty || passwordInput.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Username dan password wajib diisi.'),
        ),
      );
      return;
    }

    try {
      // Ambil data user dari /users/{usernameInput}
      final data = await _getJson('users/$usernameInput');

      if (data == null) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('User "$usernameInput" tidak ditemukan.'),
          ),
        );
        return;
      }

      debugPrint('[LOGIN] Data user: $data');

      final role = data['role']?.toString() ?? '';
      // di DB-mu tidak ada "nama", jadi pakai username/from DB
      final usernameDb = data['username']?.toString() ?? usernameInput;
      final nama = data['nama']?.toString() ?? usernameDb;

      // ====== CEK PASSWORD (mendukung plaintext & bcrypt) ======
      final plainPassword = data['password']?.toString();
      final passwordHash = data['password_hash']?.toString();
      final passwordHashedFlag = data['password_hashed'] == true;

      bool passwordValid = false;

      if (plainPassword != null && plainPassword.isNotEmpty) {
        // akun seperti "rahmat" atau "Jumrianti" → punya field password
        passwordValid = (plainPassword == passwordInput);
      } else if ((passwordHash != null && passwordHash.isNotEmpty) ||
          passwordHashedFlag) {
        // akun seperti "admin" atau "Jumi" → hanya password_hash
        try {
          if (passwordHash != null && passwordHash.isNotEmpty) {
            passwordValid = BCrypt.checkpw(passwordInput, passwordHash);
          }
        } catch (e) {
          debugPrint('[LOGIN] BCrypt error: $e');
          passwordValid = false;
        }
      }

      if (!passwordValid) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Password salah.'),
          ),
        );
        return;
      }

      // ====== CEK ROLE ======
      if (role.isEmpty) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Role untuk akun ini belum diatur.'),
          ),
        );
        return;
      }

      final lowerRole = role.toLowerCase().trim();
      debugPrint('[LOGIN] lowerRole="$lowerRole"');

      // Peta role -> route
      String? routeName;
      if (lowerRole == 'admin_sistem' ||
          lowerRole == 'admin sistem' ||
          lowerRole == 'admin' ||
          lowerRole == 'admin system') {
        routeName = '/admin';
      } else if (lowerRole == 'atasan') {
        routeName = '/atasan';
      } else if (lowerRole == 'petugas') {
        routeName = '/petugas';
      }

      if (routeName == null) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Role "$role" belum dikonfigurasi di aplikasi.'),
          ),
        );
        return;
      }

      if (!mounted) return;

      // Login berhasil → pindah ke dashboard sesuai role
      Navigator.pushReplacementNamed(
        context,
        routeName,
        arguments: {
          'username': usernameDb,
          'nama': nama,
          'role': role,
        },
      );
    } on TimeoutException {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Timeout saat menghubungi database.'),
        ),
      );
    } catch (e, st) {
      debugPrint('[LOGIN][ERROR] $e');
      debugPrint('[LOGIN][STACK] $st');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal login / baca database:\n$e'),
        ),
      );
    }
  }

  // ======== UI (DESAIN TIDAK DIUBAH) ========

  @override
  Widget build(BuildContext context) {
    final screenHeight = MediaQuery.of(context).size.height;
    final screenWidth = MediaQuery.of(context).size.width;

    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            child: Container(
              width: screenWidth * 0.9,
              margin: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(25),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.15),
                    blurRadius: 12,
                    offset: const Offset(0, 5),
                  ),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(25),
                child: Container(
                  width: double.infinity,
                  height: screenHeight * 0.87,
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      colors: [Color(0xFF1565C0), Color(0xFF0A47A3)],
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                    ),
                  ),
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      Column(
                        mainAxisAlignment: MainAxisAlignment.start,
                        children: [
                          const SizedBox(height: 30),
                          Image.asset(
                            'assets/logo.png',
                            height: 70,
                            fit: BoxFit.contain,
                          ),
                          const SizedBox(height: 12),
                          const Text(
                            'Dinas Sosial Parepare',
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 28,
                              letterSpacing: 0.5,
                            ),
                          ),
                          const SizedBox(height: 20),
                          Container(
                            width: screenWidth * 0.8,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 20,
                              vertical: 25,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(15),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withOpacity(0.25),
                                  blurRadius: 10,
                                  offset: const Offset(0, 5),
                                ),
                              ],
                            ),
                            child: Column(
                              children: [
                                const Text(
                                  'Selamat Datang',
                                  style: TextStyle(
                                    color: Color(0xFF0A47A3),
                                    fontSize: 25,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                const SizedBox(height: 10),
                                const Text(
                                  'Silahkan masukkan username dan password',
                                  style: TextStyle(
                                    color: Colors.black54,
                                    fontSize: 13,
                                  ),
                                  textAlign: TextAlign.center,
                                ),
                                const SizedBox(height: 20),

                                // USERNAME
                                TextField(
                                  controller: _usernameController,
                                  textInputAction: TextInputAction.next,
                                  decoration: InputDecoration(
                                    prefixIcon:
                                    const Icon(Icons.person_outline),
                                    hintText: 'Username',
                                    filled: true,
                                    fillColor: const Color(0xFFF3F4F6),
                                    contentPadding:
                                    const EdgeInsets.symmetric(
                                      vertical: 14,
                                      horizontal: 12,
                                    ),
                                    border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(12),
                                      borderSide: BorderSide.none,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 12),

                                // PASSWORD + ICON MATA
                                TextField(
                                  controller: _passwordController,
                                  obscureText: _obscurePassword,
                                  textInputAction: TextInputAction.done,
                                  onSubmitted: (_) => _handleLogin(context),
                                  decoration: InputDecoration(
                                    prefixIcon:
                                    const Icon(Icons.lock_outline),
                                    hintText: 'Password',
                                    filled: true,
                                    fillColor: const Color(0xFFF3F4F6),
                                    contentPadding:
                                    const EdgeInsets.symmetric(
                                      vertical: 14,
                                      horizontal: 12,
                                    ),
                                    border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(12),
                                      borderSide: BorderSide.none,
                                    ),
                                    suffixIcon: IconButton(
                                      icon: Icon(
                                        _obscurePassword
                                            ? Icons.visibility_off
                                            : Icons.visibility,
                                      ),
                                      onPressed: () {
                                        setState(() {
                                          _obscurePassword =
                                          !_obscurePassword;
                                        });
                                      },
                                    ),
                                  ),
                                ),
                                
                                // TOMBOL LOGIN & KEMBALI
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    ElevatedButton(
                                      onPressed: () {
                                        Navigator.pop(context);
                                      },
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: Colors.red,
                                        foregroundColor: Colors.white,
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 24,
                                          vertical: 10,
                                        ),
                                        shape: RoundedRectangleBorder(
                                          borderRadius:
                                          BorderRadius.circular(30),
                                        ),
                                      ),
                                      child: const Text(
                                        'Kembali',
                                        style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 14,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 15),
                                    ElevatedButton(
                                      onPressed: () => _handleLogin(context),
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: Colors.green,
                                        foregroundColor: Colors.white,
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 28,
                                          vertical: 10,
                                        ),
                                        shape: RoundedRectangleBorder(
                                          borderRadius:
                                          BorderRadius.circular(30),
                                        ),
                                      ),
                                      child: const Text(
                                        'Masuk',
                                        style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 14,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),

                                const SizedBox(height: 12),
                              ],
                            ),
                          ),
                        ],
                      ),

                      // Dekorasi bawah
                      Positioned(
                        bottom: 0,
                        child: Stack(
                          alignment: Alignment.bottomCenter,
                          children: [
                            Positioned(
                              bottom: 10,
                              left: 20,
                              child: Image.asset(
                                'assets/daun_kiri.png',
                                height: 45,
                                fit: BoxFit.contain,
                              ),
                            ),
                            Positioned(
                              bottom: 10,
                              right: 20,
                              child: Image.asset(
                                'assets/daun_kanan.png',
                                height: 45,
                                fit: BoxFit.contain,
                              ),
                            ),
                            Image.asset(
                              'assets/monumen2.png',
                              height: 125,
                              fit: BoxFit.contain,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

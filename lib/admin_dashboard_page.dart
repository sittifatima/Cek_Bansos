import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

// Base URL RTDB yang sama dengan login_page.dart
const String rtdbBaseUrl =
    'https://bansos-app-a91b8-default-rtdb.firebaseio.com';

class AdminDashboardPage extends StatefulWidget {
  final String nama;
  final String username;

  const AdminDashboardPage({
    super.key,
    required this.nama,
    required this.username,
  });

  @override
  State<AdminDashboardPage> createState() => _AdminDashboardPageState();
}

class _AdminDashboardPageState extends State<AdminDashboardPage> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();

  int _selectedMenuIndex = 0; // 0 = Dashboard, 1 = Data Akun
  bool _showAddAtasanForm = false;

  // Controller form tambah atasan
  final TextEditingController _usernameC = TextEditingController();
  final TextEditingController _jabatanC = TextEditingController();
  final TextEditingController _passwordC = TextEditingController();
  final TextEditingController _konfirmasiC = TextEditingController();

  // Satu state untuk kedua field password
  bool _obscurePasswords = true;

  // LIST ATASAN dari Firebase
  List<Map<String, String>> _atasanList = [];
  bool _isLoadingAtasan = false;

  @override
  void initState() {
    super.initState();
    _fetchAtasan();
  }

  @override
  void dispose() {
    _usernameC.dispose();
    _jabatanC.dispose();
    _passwordC.dispose();
    _konfirmasiC.dispose();
    super.dispose();
  }

  // =========================
  // HELPER DIALOG MODERN
  // =========================
  Future<bool?> _showConfirmDialog({
    required String title,
    required String message,
    required String confirmText,
    Color confirmColor = const Color(0xFF1565C0),
    IconData icon = Icons.help_outline_rounded,
  }) {
    return showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) {
        return Dialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: confirmColor.withOpacity(0.1),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    icon,
                    size: 30,
                    color: confirmColor,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  title,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF0E2A47),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  message,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 13,
                    color: Colors.black87,
                  ),
                ),
                const SizedBox(height: 18),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton(
                      onPressed: () => Navigator.of(ctx).pop(false),
                      child: const Text(
                        'Batal',
                        style: TextStyle(
                          fontSize: 13,
                          color: Colors.black54,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    ElevatedButton(
                      onPressed: () => Navigator.of(ctx).pop(true),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: confirmColor,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 8,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(30),
                        ),
                        textStyle: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      child: Text(confirmText),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  // =========================
  // FUNGSI AMBIL DATA ATASAN
  // =========================
  Future<void> _fetchAtasan() async {
    setState(() {
      _isLoadingAtasan = true;
    });

    try {
      final uri = Uri.parse('$rtdbBaseUrl/users.json');
      final resp = await http.get(uri).timeout(const Duration(seconds: 8));

      if (resp.statusCode != 200 || resp.body == 'null') {
        setState(() {
          _atasanList = [];
        });
        return;
      }

      final Map<String, dynamic> data = jsonDecode(resp.body);

      final List<Map<String, String>> list = [];
      data.forEach((key, value) {
        if (value is Map) {
          final role = value['role']?.toString().toLowerCase().trim() ?? '';
          if (role == 'atasan') {
            final username = value['username']?.toString() ?? key.toString();
            final jabatan = value['jabatan']?.toString() ?? 'Atasan';
            list.add({
              'username': username,
              'jabatan': jabatan,
            });
          }
        }
      });

      setState(() {
        _atasanList = list;
      });
    } on TimeoutException {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Timeout saat mengambil data atasan.'),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Gagal mengambil data atasan: $e'),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isLoadingAtasan = false;
        });
      }
    }
  }

  // =========================
  // RESET PASSWORD ATASAN
  // =========================
  Future<void> _resetPasswordAtasan(String username) async {
    // Konfirmasi dulu
    final bool? ok = await _showConfirmDialog(
      title: 'Reset Password?',
      message:
      'Password akun "$username" akan direset ke password default 12345678.\n\nLanjutkan?',
      confirmText: 'Ya, reset',
      confirmColor: const Color(0xFFFFA000),
      icon: Icons.restart_alt_rounded,
    );

    if (ok != true) return;

    try {
      final uri = Uri.parse('$rtdbBaseUrl/users/$username.json');

      // Kita hanya update field password & password_hashed
      final body = {
        'password': '12345678',
        'password_hashed': false,
      };

      final resp = await http
          .patch(
        uri,
        body: jsonEncode(body),
      )
          .timeout(const Duration(seconds: 8));

      if (!mounted) return;

      if (resp.statusCode == 200) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Password akun "$username" berhasil direset ke 12345678.',
            ),
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Gagal reset password (HTTP ${resp.statusCode}).',
            ),
          ),
        );
      }
    } on TimeoutException {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Timeout saat reset password.'),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal reset password: $e'),
        ),
      );
    }
  }

  // =========================
  // HAPUS AKUN ATASAN
  // =========================
  Future<void> _hapusAkunAtasan(String username) async {
    final bool? ok = await _showConfirmDialog(
      title: 'Hapus Akun?',
      message:
      'Akun atasan "$username" akan dihapus dari sistem dan tidak bisa login lagi.\n\nYakin ingin menghapus?',
      confirmText: 'Ya, hapus',
      confirmColor: Colors.red,
      icon: Icons.delete_forever_rounded,
    );

    if (ok != true) return;

    try {
      final uri = Uri.parse('$rtdbBaseUrl/users/$username.json');

      final resp = await http.delete(uri).timeout(const Duration(seconds: 8));

      if (!mounted) return;

      if (resp.statusCode == 200) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Akun atasan "$username" berhasil dihapus.'),
          ),
        );
        // Refresh list setelah delete
        await _fetchAtasan();
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Gagal menghapus akun (HTTP ${resp.statusCode}).'),
          ),
        );
      }
    } on TimeoutException {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Timeout saat menghapus akun atasan.'),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal menghapus akun atasan: $e'),
        ),
      );
    }
  }

  // =========================
  // SIMPAN ATASAN BARU KE FIREBASE
  // =========================
  Future<void> _submitTambahAtasan() async {
    final username = _usernameC.text.trim();
    final jabatan = _jabatanC.text.trim();
    final password = _passwordC.text.trim();

    final body = {
      'username': username,
      'jabatan': jabatan,
      'password': password,
      'password_hashed': false, // karena disimpan plaintext
      'role': 'atasan',
    };

    try {
      final uri = Uri.parse('$rtdbBaseUrl/users/$username.json');
      final resp = await http
          .put(
        uri,
        body: jsonEncode(body),
      )
          .timeout(const Duration(seconds: 8));

      if (resp.statusCode == 200) {
        if (!mounted) return;

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Akun atasan "$username" berhasil ditambahkan.'),
          ),
        );

        _usernameC.clear();
        _jabatanC.clear();
        _passwordC.clear();
        _konfirmasiC.clear();

        await _fetchAtasan();

        setState(() {
          _showAddAtasanForm = false;
        });
      } else {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Gagal menyimpan data (HTTP ${resp.statusCode}).'),
          ),
        );
      }
    } on TimeoutException {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Timeout saat menyimpan data atasan.'),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal menyimpan data atasan: $e'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      key: _scaffoldKey,
      drawer: _buildDrawer(context),
      backgroundColor: const Color(0xFFF5F6FA),
      appBar: PreferredSize(
        preferredSize: const Size.fromHeight(60),
        child: _buildTopBar(context),
      ),
      body: SafeArea(
        child: _selectedMenuIndex == 0
            ? _buildDashboardContent()
            : (_showAddAtasanForm ? _buildAddAtasanForm() : _buildDataAkunContent()),
      ),
    );
  }

  // =========================
  // TOP BAR PUTIH (LOGO + HAMBURGER)
  // =========================
  Widget _buildTopBar(BuildContext context) {
    return Container(
      color: Colors.white,
      child: SafeArea(
        bottom: false,
        child: Row(
          children: [
            IconButton(
              icon: const Icon(Icons.menu, color: Color(0xFF0E2A47)),
              onPressed: () => _scaffoldKey.currentState?.openDrawer(),
            ),
            const SizedBox(width: 4),
            Image.asset(
              'assets/logo.png',
              height: 30,
              fit: BoxFit.contain,
            ),
            const SizedBox(width: 8),
            const Expanded(
              child: Text(
                'DINAS SOSIAL PARE-PARE',
                style: TextStyle(
                  color: Color(0xFF0E2A47),
                  fontWeight: FontWeight.w700,
                  fontSize: 14,
                  letterSpacing: 0.5,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: 12),
          ],
        ),
      ),
    );
  }

  // =========================
  // SIDEBAR
  // =========================
  Widget _buildDrawer(BuildContext context) {
    return Drawer(
      child: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xFF0E2A47), Color(0xFF1565C0)],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
        ),
        child: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Logo + judul di atas
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: Row(
                  children: [
                    Image.asset(
                      'assets/logo.png',
                      height: 32,
                      fit: BoxFit.contain,
                    ),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text(
                        'DINAS SOSIAL PARE-PARE',
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                          fontSize: 14,
                          letterSpacing: 0.6,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),

              // Profil admin di sidebar
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 24,
                      backgroundColor: Colors.white,
                      child: Text(
                        widget.nama.isNotEmpty ? widget.nama[0].toUpperCase() : 'A',
                        style: const TextStyle(
                          color: Color(0xFF0E2A47),
                          fontWeight: FontWeight.bold,
                          fontSize: 18,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Admin Sistem',
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                              fontSize: 15,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            widget.username,
                            style: const TextStyle(
                              color: Colors.white70,
                              fontSize: 13,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 8),

              _drawerMenuItem(
                icon: Icons.dashboard_rounded,
                label: 'Dashboard',
                selected: _selectedMenuIndex == 0,
                onTap: () {
                  setState(() {
                    _selectedMenuIndex = 0;
                    _showAddAtasanForm = false;
                  });
                  Navigator.pop(context);
                },
              ),
              _drawerMenuItem(
                icon: Icons.people_alt_rounded,
                label: 'Data Akun',
                selected: _selectedMenuIndex == 1,
                onTap: () {
                  setState(() {
                    _selectedMenuIndex = 1;
                    _showAddAtasanForm = false;
                  });
                  Navigator.pop(context);
                  _fetchAtasan();
                },
              ),

              const Spacer(),

              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                child: InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () {
                    Navigator.pop(context);
                    Navigator.of(context).pushNamedAndRemoveUntil('/login', (r) => false);
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.08),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      children: const [
                        Icon(Icons.logout_rounded, color: Colors.red),
                        SizedBox(width: 10),
                        Text(
                          'Log Out',
                          style: TextStyle(
                            color: Colors.red,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _drawerMenuItem({
    required IconData icon,
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: selected ? Colors.white : Colors.transparent,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Row(
            children: [
              Icon(
                icon,
                color: selected ? const Color(0xFF0E2A47) : Colors.white,
              ),
              const SizedBox(width: 10),
              Text(
                label,
                style: TextStyle(
                  color: selected ? const Color(0xFF0E2A47) : Colors.white,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // =========================
  // DASHBOARD CONTENT
  // =========================
  Widget _buildDashboardContent() {
    final int totalAtasan = _atasanList.length;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Dashboard Admin Sistem',
            style: TextStyle(
              color: Color(0xFF0E2A47),
              fontSize: 22,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Selamat datang, ${widget.nama}',
            style: const TextStyle(
              color: Colors.black54,
              fontSize: 13,
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(18),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.05),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: const Color(0xFFEEF3FF),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(
                          Icons.people_alt_rounded,
                          color: Color(0xFF1565C0),
                          size: 26,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Total Akun Atasan',
                            style: TextStyle(
                              color: Color(0xFF0E2A47),
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '$totalAtasan',
                            style: const TextStyle(
                              color: Color(0xFF1565C0),
                              fontSize: 20,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // =========================
  // DATA AKUN LIST – CARD + SCROLL V/H
  // =========================
  Widget _buildDataAkunContent() {
    final size = MediaQuery.of(context).size;
    final double screenWidth = size.width;
    final double tableWidth = screenWidth < 560 ? 560 : screenWidth - 32;
    final double tableHeight = size.height * 0.45;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Data Akun Atasan',
            style: TextStyle(
              color: Color(0xFF0E2A47),
              fontSize: 22,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'Kelola akun atasan yang akan meninjau dan mengelola petugas.',
            style: TextStyle(
              color: Colors.black54,
              fontSize: 13,
            ),
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Daftar Akun Atasan',
                style: TextStyle(
                  color: Color(0xFF0E2A47),
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
              ElevatedButton.icon(
                onPressed: () {
                  setState(() {
                    _showAddAtasanForm = true;
                  });
                },
                icon: const Icon(Icons.add),
                label: const Text('Tambah Akun Atasan'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF1565C0),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(30),
                  ),
                  textStyle: const TextStyle(fontSize: 13),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: SizedBox(
              width: tableWidth,
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.04),
                      blurRadius: 8,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: Column(
                  children: [
                    // HEADER
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      decoration: const BoxDecoration(
                        borderRadius: BorderRadius.vertical(
                          top: Radius.circular(14),
                        ),
                        color: Color(0xFFF5F7FB),
                      ),
                      child: Row(
                        children: const [
                          Expanded(
                            flex: 1,
                            child: Text(
                              'No',
                              style: TextStyle(
                                fontWeight: FontWeight.w600,
                                color: Color(0xFF0E2A47),
                                fontSize: 13,
                              ),
                            ),
                          ),
                          Expanded(
                            flex: 3,
                            child: Text(
                              'Username',
                              style: TextStyle(
                                fontWeight: FontWeight.w600,
                                color: Color(0xFF0E2A47),
                                fontSize: 13,
                              ),
                            ),
                          ),
                          Expanded(
                            flex: 3,
                            child: Text(
                              'Jabatan',
                              style: TextStyle(
                                fontWeight: FontWeight.w600,
                                color: Color(0xFF0E2A47),
                                fontSize: 13,
                              ),
                            ),
                          ),
                          Expanded(
                            flex: 3,
                            child: Text(
                              'Aksi',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontWeight: FontWeight.w600,
                                color: Color(0xFF0E2A47),
                                fontSize: 13,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Divider(height: 1),
                    SizedBox(
                      height: tableHeight,
                      child: _isLoadingAtasan
                          ? const Center(
                        child: CircularProgressIndicator(),
                      )
                          : _atasanList.isEmpty
                          ? const Center(
                        child: Text(
                          'Belum ada akun atasan.',
                          style: TextStyle(
                            color: Colors.black54,
                            fontSize: 13,
                          ),
                        ),
                      )
                          : Scrollbar(
                        thumbVisibility: true,
                        child: ListView.separated(
                          padding: const EdgeInsets.symmetric(
                              vertical: 4, horizontal: 0),
                          itemCount: _atasanList.length,
                          separatorBuilder: (_, __) =>
                          const Divider(height: 1),
                          itemBuilder: (context, i) {
                            final item = _atasanList[i];
                            final index = i + 1;
                            final username = item['username'] ?? '-';
                            final jabatan = item['jabatan'] ?? '-';

                            return Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 8,
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    flex: 1,
                                    child: Text(
                                      '$index',
                                      style: const TextStyle(fontSize: 13),
                                    ),
                                  ),
                                  Expanded(
                                    flex: 3,
                                    child: Text(
                                      username,
                                      style: const TextStyle(fontSize: 13),
                                    ),
                                  ),
                                  Expanded(
                                    flex: 3,
                                    child: Text(
                                      jabatan,
                                      style: const TextStyle(fontSize: 13),
                                    ),
                                  ),
                                  Expanded(
                                    flex: 3,
                                    child: Row(
                                      mainAxisAlignment:
                                      MainAxisAlignment.center,
                                      children: [
                                        TextButton(
                                          onPressed: () {
                                            if (username == '-' ||
                                                username.isEmpty) {
                                              return;
                                            }
                                            _resetPasswordAtasan(username);
                                          },
                                          style: TextButton.styleFrom(
                                            padding: const EdgeInsets
                                                .symmetric(
                                                horizontal: 10,
                                                vertical: 4),
                                            backgroundColor:
                                            const Color(0xFFFFF4D6),
                                            foregroundColor:
                                            const Color(0xFFFFA000),
                                            minimumSize: Size.zero,
                                            tapTargetSize:
                                            MaterialTapTargetSize
                                                .shrinkWrap,
                                          ),
                                          child: const Text(
                                            'Reset',
                                            style: TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        TextButton(
                                          onPressed: () {
                                            if (username == '-' ||
                                                username.isEmpty) {
                                              return;
                                            }
                                            _hapusAkunAtasan(username);
                                          },
                                          style: TextButton.styleFrom(
                                            padding: const EdgeInsets
                                                .symmetric(
                                                horizontal: 10,
                                                vertical: 4),
                                            backgroundColor:
                                            const Color(0xFFFFE4E4),
                                            foregroundColor: Colors.red,
                                            minimumSize: Size.zero,
                                            tapTargetSize:
                                            MaterialTapTargetSize
                                                .shrinkWrap,
                                          ),
                                          child: const Text(
                                            'Hapus',
                                            style: TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // =========================
  // FORM TAMBAH ATASAN
  // =========================
  Widget _buildAddAtasanForm() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ========= PERBAIKAN OVERFLOW (RESPONSIVE HEADER) =========
          LayoutBuilder(
            builder: (context, constraints) {
              final bool isNarrow = constraints.maxWidth < 420;

              if (isNarrow) {
                // Layar sempit: judul di atas, tombol di bawah (tidak overflow)
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Tambah Akun Atasan',
                      style: TextStyle(
                        color: Color(0xFF0E2A47),
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton(
                        onPressed: () {
                          setState(() {
                            _showAddAtasanForm = false;
                          });
                        },
                        style: TextButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        child: const Text(
                          'Kembali ke daftar',
                          style: TextStyle(
                            color: Color(0xFF1565C0),
                            fontSize: 13,
                          ),
                        ),
                      ),
                    ),
                  ],
                );
              }

              // Layar lebar: tetap row, tapi aman (judul fleksibel)
              return Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Tambah Akun Atasan',
                      style: TextStyle(
                        color: Color(0xFF0E2A47),
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  TextButton(
                    onPressed: () {
                      setState(() {
                        _showAddAtasanForm = false;
                      });
                    },
                    child: const Text(
                      'Kembali ke daftar',
                      style: TextStyle(
                        color: Color(0xFF1565C0),
                        fontSize: 13,
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
          // =========================================================

          const SizedBox(height: 16),
          Container(
            width: double.infinity,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.05),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Username Atasan',
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 6),
                TextField(
                  controller: _usernameC,
                  decoration: _inputDecoration('mis. rahmat2'),
                ),
                const SizedBox(height: 16),
                const Text(
                  'Jabatan',
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 6),
                TextField(
                  controller: _jabatanC,
                  decoration: _inputDecoration('mis. Kepala Bidang'),
                ),
                const SizedBox(height: 16),
                const Text(
                  'Password',
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 6),
                TextField(
                  controller: _passwordC,
                  obscureText: _obscurePasswords,
                  decoration: _inputDecoration(
                    '',
                    suffixIcon: IconButton(
                      icon: Icon(
                        _obscurePasswords ? Icons.visibility_off : Icons.visibility,
                      ),
                      onPressed: () {
                        setState(() {
                          _obscurePasswords = !_obscurePasswords;
                        });
                      },
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  'Konfirmasi Password',
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 6),
                TextField(
                  controller: _konfirmasiC,
                  obscureText: _obscurePasswords,
                  decoration: _inputDecoration(
                    '',
                    suffixIcon: IconButton(
                      icon: Icon(
                        _obscurePasswords ? Icons.visibility_off : Icons.visibility,
                      ),
                      onPressed: () {
                        setState(() {
                          _obscurePasswords = !_obscurePasswords;
                        });
                      },
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    OutlinedButton(
                      onPressed: () {
                        setState(() {
                          _showAddAtasanForm = false;
                        });
                      },
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.red,
                        side: const BorderSide(color: Colors.red),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 20,
                          vertical: 10,
                        ),
                      ),
                      child: const Text('Batalkan'),
                    ),
                    const SizedBox(width: 12),
                    ElevatedButton(
                      onPressed: () {
                        if (_usernameC.text.trim().isEmpty ||
                            _jabatanC.text.trim().isEmpty ||
                            _passwordC.text.trim().isEmpty ||
                            _konfirmasiC.text.trim().isEmpty) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                'Semua field wajib diisi terlebih dahulu.',
                              ),
                            ),
                          );
                          return;
                        }
                        if (_passwordC.text != _konfirmasiC.text) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                'Konfirmasi password tidak sama.',
                              ),
                            ),
                          );
                          return;
                        }

                        _submitTambahAtasan();
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF1565C0),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 20,
                          vertical: 10,
                        ),
                      ),
                      child: const Text('Tambahkan'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  InputDecoration _inputDecoration(String hint, {Widget? suffixIcon}) {
    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(fontSize: 13, color: Colors.black45),
      filled: true,
      fillColor: const Color(0xFFF5F7FB),
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide.none,
      ),
      suffixIcon: suffixIcon,
    );
  }
}

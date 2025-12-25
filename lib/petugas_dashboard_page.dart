import 'dart:async';
import 'dart:convert';
import 'dart:io' as io;

import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import 'package:firebase_auth/firebase_auth.dart';


// TAMBAHAN UNTUK CSV & PDF
import 'package:file_picker/file_picker.dart';
import 'package:csv/csv.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:pdf/pdf.dart';
import 'package:path_provider/path_provider.dart';
import 'package:open_file/open_file.dart';


const String rtdbBaseUrl =
    'https://bansos-app-a91b8-default-rtdb.firebaseio.com';

class PetugasDashboardPage extends StatefulWidget {
  final String nama;
  final String username;

  const PetugasDashboardPage({
    super.key,
    required this.nama,
    required this.username,
  });

  @override
  State<PetugasDashboardPage> createState() => _PetugasDashboardPageState();
}

class _PetugasDashboardPageState extends State<PetugasDashboardPage> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();

  // 0 = Dashboard, 1 = Data Penerima, 2 = Jenis Bantuan, 3 = Profil
  int _selectedMenuIndex = 0;

  // ===== STATE DASHBOARD =====
  int _selectedYear = DateTime.now().year;
  String _selectedJenis = 'Semua';

  final List<int> _yearOptions = [2023, 2024, 2025];
  final List<String> _jenisOptions = [
    'Semua',
    'Atensi',
    'PKH',
    'Sembako',
    'PBI',
    'Rastra',
  ];

  int _totalPenerima = 0;
  int _jenisBantuanAktif = 0;
  bool _isLoadingSummary = false;

  // ===== ANALYTICS (CHARTS) =====
  Map<String, double> _barData = <String, double>{};
  List<double> _monthlyData = List<double>.filled(12, 0);
  double _barMaxY = 5;
  double _lineMaxY = 5;

  // ===== STATE DATA PENERIMA =====
  final DateFormat _dateFormat = DateFormat('dd/MM/yyyy');
  bool _isLoadingPenerima = false;
  List<_PenerimaItem> _allPenerima = [];
  List<_PenerimaItem> _filteredPenerima = [];

  // TAMBAHAN
  bool _isImportingCsv = false;
  bool _isExportingPdf = false;

  final TextEditingController _nikSearchC = TextEditingController();
  String _filterYear = 'Semua';
  String _filterMonth = 'Semua';

  final List<String> _filterYearOptions = ['Semua', '2023', '2024', '2025'];
  final List<String> _filterMonthOptions = const [
    'Semua',
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'Mei',
    'Jun',
    'Jul',
    'Agu',
    'Sep',
    'Okt',
    'Nov',
    'Des',
  ];

  // ===== STATE JENIS BANTUAN =====
  bool _isLoadingJenis = false;
  bool _isSavingJenis = false;
  List<_JenisBantuanItem> _jenisList = [];
  bool _isJenisFormOpen = false;
  String? _editingJenisId;

  final TextEditingController _namaJenisC = TextEditingController();
  String _selectedKategoriJenis = 'Disabilitas & Lansia';

  final List<String> _kategoriOptions = const [
    'Disabilitas & Lansia',
    'Kesehatan (BPJS)',
    'Keluarga Miskin (Kondisional)',
    'Pangan Pokok',
  ];

  // ===== STATE PROFIL (UBAH PASSWORD) =====
  final TextEditingController _pwdNowC = TextEditingController();
  final TextEditingController _pwdNewC = TextEditingController();
  final TextEditingController _pwdConfirmC = TextEditingController();

  bool _obscureNow = true;
  bool _obscureNew = true;
  bool _obscureConfirm = true;

  bool _isSavingPassword = false;

  @override
  void initState() {
    super.initState();
    _fetchDashboardSummary();
    _fetchJenisBantuanFromFirebase();
  }

  @override
  void dispose() {
    _nikSearchC.dispose();
    _namaJenisC.dispose();

    // ===== dispose controller PROFIL (UBAH PASSWORD) =====
    _pwdNowC.dispose();
    _pwdNewC.dispose();
    _pwdConfirmC.dispose();

    super.dispose();
  }

  // =========================
  // DASHBOARD SUMMARY
  // =========================
  Future<void> _fetchDashboardSummary() async {
    setState(() {
      _isLoadingSummary = true;
    });

    try {
      // Satu sumber data: penerima
      await _fetchPenerimaFromFirebase();
    } finally {
      if (mounted) {
        setState(() {
          _isLoadingSummary = false;
        });
      }
    }
  }

  String _norm(String s) => s.trim().toLowerCase();
  // =========================
// FIX SYNC COUNT: PARSER TANGGAL & JENIS
// =========================
  DateTime? _parseTanggal(dynamic raw) {
    if (raw == null) return null;

    // Timestamp numeric (ms / s)
    if (raw is int) {
      if (raw <= 0) return null;

      // >= 1e12 => milliseconds
      if (raw >= 1000000000000) {
        return DateTime.fromMillisecondsSinceEpoch(raw);
      }
      // >= 1e9 => seconds
      if (raw >= 1000000000) {
        return DateTime.fromMillisecondsSinceEpoch(raw * 1000);
      }
      // fallback assume ms
      return DateTime.fromMillisecondsSinceEpoch(raw);
    }
    if (raw is double) return _parseTanggal(raw.toInt());

    // String date
    if (raw is String) {
      final s = raw.trim();
      if (s.isEmpty) return null;

      // numeric string timestamp
      final n = int.tryParse(s);
      if (n != null) return _parseTanggal(n);

      // ISO first
      final iso = DateTime.tryParse(s);
      if (iso != null) return iso;

      // if contains time, try first token
      final firstToken = s.split(RegExp(r'\s+')).first;
      if (firstToken != s) {
        final dt = _parseTanggal(firstToken);
        if (dt != null) return dt;
      }

      // common local formats
      try {
        return DateFormat('dd/MM/yyyy').parseStrict(s);
      } catch (_) {}
      try {
        return DateFormat('dd-MM-yyyy').parseStrict(s);
      } catch (_) {}
      try {
        return DateFormat('yyyy/MM/dd').parseStrict(s);
      } catch (_) {}
      try {
        return DateFormat('yyyy-MM-dd').parseStrict(s);
      } catch (_) {}

      return null;
    }

    // Map fallback (kalau ada struktur khusus)
    if (raw is Map) {
      final v = raw['timestamp'] ?? raw['value'];
      return _parseTanggal(v);
    }

    return null;
  }

  List<String> _parseJenisBantuan(dynamic raw) {
    if (raw == null) return [];

    // normal: List
    if (raw is List) {
      return raw.map((e) => e.toString()).toList();
    }

    // Bisa Map:
    // 1) {"Atensi": true, "PKH": true}
    // 2) {"0":"Atensi","1":"PKH"}
    if (raw is Map) {
      final values = raw.values.toList();
      final allBool = values.isNotEmpty && values.every((v) => v is bool);
      if (allBool) {
        return raw.entries
            .where((e) => e.value == true)
            .map((e) => e.key.toString())
            .toList();
      }
      return raw.values.map((e) => e.toString()).toList();
    }

    // Kadang string "Atensi,PKH"
    if (raw is String) {
      return raw
          .split(RegExp(r'[;,|]'))
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty)
          .toList();
    }

    return [];
  }

  bool _matchesDashboardFilter(_PenerimaItem p) {
    // Year filter
    if (p.tanggal == null || p.tanggal!.year != _selectedYear) return false;

    // Jenis filter
    if (_selectedJenis == 'Semua') return true;

    final target = _norm(_selectedJenis);
    for (final b in p.bantuan) {
      if (_norm(b.nama) == target) return true;
    }
    return false;
  }

  void _recomputeDashboardAnalytics() {
    // 1) Pastikan opsi tahun menyesuaikan data
    final years = <int>{};
    for (final p in _allPenerima) {
      final y = p.tanggal?.year;
      if (y != null) years.add(y);
    }
    if (years.isNotEmpty) {
      final sortedYears = years.toList()..sort((a, b) => b.compareTo(a));
      _yearOptions
        ..clear()
        ..addAll(sortedYears);

      if (!_yearOptions.contains(_selectedYear)) {
        _selectedYear = _yearOptions.first;
      }

      _filterYearOptions
        ..clear()
        ..add('Semua')
        ..addAll(sortedYears.map((e) => e.toString()));

      if (_filterYear != 'Semua' && !_filterYearOptions.contains(_filterYear)) {
        _filterYear = 'Semua';
      }
    }

    // 2) Filter data untuk dashboard
    final filtered = _allPenerima.where(_matchesDashboardFilter).toList();

    // 3) Summary cards
    final jenisSet = <String>{};
    for (final p in filtered) {
      for (final b in p.bantuan) {
        final t = b.nama.trim();
        if (t.isNotEmpty) jenisSet.add(_norm(t));
      }
    }

    _totalPenerima = filtered.length;
    _jenisBantuanAktif = jenisSet.length;

    // 4) Bar chart: count per kecamatan
    final counts = <String, int>{};
    for (final p in filtered) {
      final k = p.kecamatan.trim().isEmpty ? 'Tidak diketahui' : p.kecamatan.trim();
      counts[k] = (counts[k] ?? 0) + 1;
    }

    final barKeys = counts.keys.toList()..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
    final newBar = <String, double>{};
    for (final k in barKeys) {
      newBar[k] = (counts[k] ?? 0).toDouble();
    }
    _barData = newBar;

    final maxBar = newBar.values.isEmpty ? 0 : newBar.values.reduce((a, b) => a > b ? a : b);
    _barMaxY = (maxBar <= 0) ? 5 : (maxBar + 1);

    // 5) Line chart: monthly count
    final monthly = List<double>.filled(12, 0);
    for (final p in filtered) {
      final t = p.tanggal;
      if (t == null) continue;
      final m = t.month;
      if (m >= 1 && m <= 12) monthly[m - 1] += 1;
    }
    _monthlyData = monthly;

    final maxLine = monthly.isEmpty ? 0 : monthly.reduce((a, b) => a > b ? a : b);
    _lineMaxY = (maxLine <= 0) ? 5 : (maxLine + 1);
  }

  // =========================
  // FETCH DATA PENERIMA
  // =========================
  Future<void> _fetchPenerimaFromFirebase() async {
    setState(() {
      _isLoadingPenerima = true;
    });

    try {
      final uri = Uri.parse('$rtdbBaseUrl/penerima.json');
      final resp = await http.get(uri).timeout(const Duration(seconds: 10));

      if (!mounted) return;

      if (resp.statusCode != 200 || resp.body == 'null') {
        setState(() {
          _allPenerima = [];
          _filteredPenerima = [];
        });
        _recomputeDashboardAnalytics();
        return;
      }

      final Map<String, dynamic> data = jsonDecode(resp.body);
      final List<_PenerimaItem> list = [];

      data.forEach((nikKey, value) {
        if (value is! Map) return;

        final nama = (value['nama'] ?? '').toString();
        final kecamatan = (value['kecamatan'] ?? '').toString();
        final alamat = (value['alamat'] ?? '').toString();
        final rtRw = (value['rt_rw'] ?? '').toString();
        final tanggalRaw = (value['tanggal'] ?? '').toString();

        DateTime? tgl;
        if (tanggalRaw.isNotEmpty) {
          tgl = DateTime.tryParse(tanggalRaw);
        }

        final List<dynamic> jenisListRaw =
            (value['jenis_bantuan'] as List?) ?? <dynamic>[];
        final Set<String> jenisSet =
            jenisListRaw.map((e) => e.toString()).toSet();

        final List<_BantuanInfo> bantuanList = jenisSet
            .map(
              (jb) => _BantuanInfo(
                nama: jb,
                periode: tgl == null ? '-' : _dateFormat.format(tgl),
              ),
            )
            .toList();

        list.add(
          _PenerimaItem(
            nik: nikKey.toString(),
            nama: nama,
            kecamatan: kecamatan,
            alamat: alamat,
            rtRw: rtRw,
            tanggal: tgl,
            bantuan: bantuanList,
          ),
        );
      });

      list.sort((a, b) {
        final ta = a.tanggal ?? DateTime.fromMillisecondsSinceEpoch(0);
        final tb = b.tanggal ?? DateTime.fromMillisecondsSinceEpoch(0);
        return tb.compareTo(ta);
      });

      setState(() {
        _allPenerima = list;
        _applyFiltersPenerima();
        _recomputeDashboardAnalytics();
      });
    } on TimeoutException {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Timeout saat mengambil data penerima.'),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal mengambil data penerima: $e')),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isLoadingPenerima = false;
        });
      }
    }
  }

  void _applyFiltersPenerima() {
    List<_PenerimaItem> result = List.of(_allPenerima);

    if (_filterYear != 'Semua') {
      final year = int.tryParse(_filterYear);
      if (year != null) {
        result = result
            .where((p) => p.tanggal != null && p.tanggal!.year == year)
            .toList();
      }
    }

    if (_filterMonth != 'Semua') {
      final idx = _filterMonthOptions.indexOf(_filterMonth);
      if (idx > 0) {
        final month = idx;
        result = result
            .where((p) => p.tanggal != null && p.tanggal!.month == month)
            .toList();
      }
    }

    final nikQuery = _nikSearchC.text.trim();
    if (nikQuery.isNotEmpty) {
      result = result.where((p) => p.nik.contains(nikQuery)).toList();
    }

    setState(() {
      _filteredPenerima = result;
    });
  }

  void _resetFiltersPenerima() {
    setState(() {
      _filterYear = 'Semua';
      _filterMonth = 'Semua';
      _nikSearchC.clear();
    });
    _applyFiltersPenerima();
  }

  // =========================
  // ACTION BUTTON HELPERS (DATA PENERIMA)
  // =========================
  Widget _buildActionButton({
    required VoidCallback? onPressed,
    required IconData icon,
    required String label,
    required Color background,
  }) {
    return SizedBox(
      height: 36,
      child: ElevatedButton.icon(
        onPressed: onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: background,
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          elevation: 2,
          textStyle: const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
          ),
        ),
        icon: Icon(icon, size: 16),
        label: Text(label, overflow: TextOverflow.ellipsis),
      ),
    );
  }

  Future<void> _importCsv() async {
    if (_isImportingCsv) return;

    setState(() {
      _isImportingCsv = true;
    });

    try {
      // 1. Pilih file CSV dari device
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['csv'],
        withData: true,
      );

      if (result == null || result.files.isEmpty) {
        // user batal
        return;
      }

      final file = result.files.single;
      String csvContent;

      if (file.bytes != null) {
        csvContent = utf8.decode(file.bytes!);
      } else if (file.path != null) {
        csvContent = await io.File(file.path!).readAsString();
      } else {
        throw 'Tidak dapat membaca file CSV.';
      }

      // 2. Parse CSV
      final rows = const CsvToListConverter(eol: '\n').convert(csvContent);

      if (rows.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('File CSV kosong.')),
        );
        return;
      }

      // Anggap baris pertama adalah header
      final header = rows.first
          .map((e) => e.toString().trim().toLowerCase())
          .toList();

      int idxNik = header.indexOf('nik');
      int idxNama = header.indexOf('nama');
      int idxKecamatan = header.indexOf('kecamatan');
      int idxKelurahan = header.indexOf('kelurahan');
      int idxAlamat = header.indexOf('alamat');
      int idxRtRw = header.indexOf('rt_rw');
      int idxTanggal = header.indexOf('tanggal');
      int idxJenis = header.indexOf('jenis_bantuan');

      if (idxNik == -1 ||
          idxNama == -1 ||
          idxKecamatan == -1 ||
          idxTanggal == -1 ||
          idxJenis == -1) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Header CSV tidak sesuai. Minimal butuh kolom: nik, nama, kecamatan, tanggal, jenis_bantuan.',
            ),
          ),
        );
        return;
      }

      int success = 0;
      int failed = 0;

      // 3. Kirim tiap baris (mulai index 1) ke Firebase
      for (int i = 1; i < rows.length; i++) {
        final row = rows[i];

        if (row.length <= idxNik) continue;

        final nik = row[idxNik].toString().trim();
        if (nik.isEmpty) continue;

        String nama =
            (idxNama >= 0 && idxNama < row.length) ? row[idxNama].toString() : '';
        String kecamatan = (idxKecamatan >= 0 && idxKecamatan < row.length)
            ? row[idxKecamatan].toString()
            : '';
        String kelurahan = (idxKelurahan >= 0 && idxKelurahan < row.length)
            ? row[idxKelurahan].toString()
            : '';
        String alamat = (idxAlamat >= 0 && idxAlamat < row.length)
            ? row[idxAlamat].toString()
            : '';
        String rtRw = (idxRtRw >= 0 && idxRtRw < row.length)
            ? row[idxRtRw].toString()
            : '';
        String tanggalRaw = (idxTanggal >= 0 && idxTanggal < row.length)
            ? row[idxTanggal].toString()
            : '';
        String jenisRaw = (idxJenis >= 0 && idxJenis < row.length)
            ? row[idxJenis].toString()
            : '';

        // Parse tanggal: coba dd/MM/yyyy, kalau gagal, coba DateTime.parse
        DateTime? tanggal;
        if (tanggalRaw.isNotEmpty) {
          try {
            tanggal = _dateFormat.parse(tanggalRaw);
          } catch (_) {
            try {
              tanggal = DateTime.parse(tanggalRaw);
            } catch (_) {
              tanggal = null;
            }
          }
        }

        // Pecah jenis bantuan, misal "Atensi;PKH;Sembako" atau "Atensi,PKH"
        final jenisList = jenisRaw
            .split(RegExp(r'[;,|]'))
            .map((e) => e.trim())
            .where((e) => e.isNotEmpty)
            .toList();

        if (jenisList.isEmpty) {
          // kalau kosong, abaikan baris ini
          failed++;
          continue;
        }

        final payload = {
          'nama': nama,
          'kecamatan': kecamatan,
          'kelurahan': kelurahan,
          'alamat': alamat,
          'rt_rw': rtRw,
          'tanggal': (tanggal ?? DateTime.now()).toIso8601String(),
          'jenis_bantuan': jenisList,
        };

        final uri = Uri.parse('$rtdbBaseUrl/penerima/$nik.json');

        try {
          final resp =
              await http.put(uri, body: jsonEncode(payload)).timeout(const Duration(seconds: 10));

          if (resp.statusCode == 200) {
            success++;
          } else {
            failed++;
          }
        } catch (_) {
          failed++;
        }
      }

      // Refresh data setelah impor
      await _fetchDashboardSummary();

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Impor selesai. Berhasil: $success, Gagal: $failed.',
          ),
        ),
      );
    } on TimeoutException {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Timeout saat impor CSV.'),
        ),
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal mengimpor CSV: $e'),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isImportingCsv = false;
        });
      }
    }
  }





  Future<void> _exportPdfPenerima() async {
    if (_isExportingPdf) return;

    if (_filteredPenerima.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Tidak ada data penerima untuk dicetak.'),
        ),
      );
      return;
    }

    setState(() {
      _isExportingPdf = true;
    });

    try {
      final pdf = pw.Document();

      pdf.addPage(
        pw.MultiPage(
          maxPages: 100,
          pageFormat: PdfPageFormat.a4,
          margin: const pw.EdgeInsets.all(24),
          build: (context) {
            return [
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(
                    'Laporan Data Penerima Bantuan',
                    style: pw.TextStyle(
                      fontSize: 16,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                  pw.SizedBox(height: 4),
                  pw.Text(
                    'Dinas Sosial Kota Parepare',
                    style: pw.TextStyle(fontSize: 12),
                  ),
                  pw.SizedBox(height: 4),
                  pw.Text(
                    'Dicetak: ${DateFormat('dd/MM/yyyy HH:mm').format(DateTime.now())}',
                    style: pw.TextStyle(
                      fontSize: 10,
                      color: PdfColors.grey700,
                    ),
                  ),
                  pw.SizedBox(height: 16),
                  pw.Table.fromTextArray(
                    headers: [
                      'No',
                      'NIK',
                      'Nama',
                      'Kecamatan',
                      'Tanggal',
                      'Jenis Bantuan',
                    ],
                    data: List<List<String>>.generate(
                      _filteredPenerima.length,
                      (index) {
                        final p = _filteredPenerima[index];
                        final tanggalStr =
                            p.tanggal == null ? '-' : _dateFormat.format(p.tanggal!);
                        final jenisStr = p.bantuan.map((b) => b.nama).join(', ');

                        return [
                          '${index + 1}',
                          p.nik,
                          p.nama,
                          p.kecamatan,
                          tanggalStr,
                          jenisStr,
                        ];
                      },
                    ),
                    headerStyle: pw.TextStyle(
                      fontSize: 9,
                      fontWeight: pw.FontWeight.bold,
                    ),
                    cellStyle: const pw.TextStyle(fontSize: 9),
                    headerDecoration: const pw.BoxDecoration(
                      color: PdfColors.grey300,
                    ),
                    cellAlignment: pw.Alignment.centerLeft,
                    border: pw.TableBorder.all(
                      color: PdfColors.grey500,
                      width: 0.3,
                    ),
                    columnWidths: {
                      0: const pw.FlexColumnWidth(0.6),
                      1: const pw.FlexColumnWidth(1.6),
                      2: const pw.FlexColumnWidth(2.2),
                      3: const pw.FlexColumnWidth(1.8),
                      4: const pw.FlexColumnWidth(1.3),
                      5: const pw.FlexColumnWidth(2.5),
                    },
                  ),
                ],
              ),
            ];
          },
        ),
      );

      final bytes = await pdf.save();

      final dir = await getTemporaryDirectory();
      final file = io.File(
        '${dir.path}/data_penerima_${DateTime.now().millisecondsSinceEpoch}.pdf',
      );

      await file.writeAsBytes(bytes, flush: true);

      // Buka PDF dengan aplikasi viewer di HP
      await OpenFile.open(file.path);
    } on TimeoutException {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Timeout saat membuat PDF.'),
        ),
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal membuat PDF: $e'),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isExportingPdf = false;
        });
      }
    }
  }

  // >>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>
  // TOMBOL TAMBAH PENERIMA -> BUKA HALAMAN BARU
  // >>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>
  void _tambahPenerima() async {
    final bool? needRefresh = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => const TambahPenerimaPage(),
      ),
    );

    // Jika halaman Tambah Penerima mengembalikan true,
    // refresh ringkasan dashboard & tabel penerima.
    if (needRefresh == true) {
      _fetchDashboardSummary();
    }
  }

  // ==========================================================
  // AKSI EDIT & HAPUS DATA PENERIMA
  // ==========================================================
  Future<void> _editPenerima(_PenerimaItem p) async {
    final bool? needRefresh = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => TambahPenerimaPage(
          isEdit: true,
          nikToEdit: p.nik,
        ),
      ),
    );

    if (needRefresh == true) {
      _fetchDashboardSummary();
    }
  }

  Future<void> _hapusPenerima(_PenerimaItem p) async {
    final bool? confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        return Dialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 64,
                  height: 64,
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    color: Color(0xFFFFEBEE),
                  ),
                  child: const Icon(
                    Icons.delete_forever_rounded,
                    color: Color(0xFFD32F2F),
                    size: 34,
                  ),
                ),
                const SizedBox(height: 14),
                const Text(
                  'Hapus Data Penerima?',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF0E2A47),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Data dengan NIK ${p.nik} a.n. ${p.nama} akan dihapus permanen dari sistem. Tindakan ini tidak dapat dibatalkan.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 12,
                    color: Colors.black54,
                  ),
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => Navigator.of(ctx).pop(false),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: const Color(0xFF0E2A47),
                          side: const BorderSide(color: Color(0xFFE0E3EC)),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(24),
                          ),
                          textStyle: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        child: const Text('Batalkan'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: ElevatedButton(
                        onPressed: () => Navigator.of(ctx).pop(true),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFFD32F2F),
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(24),
                          ),
                          textStyle: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        child: const Text('Ya, Hapus'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );

    if (confirm != true) return;

    try {
      final uri = Uri.parse('$rtdbBaseUrl/penerima/${p.nik}.json');
      final resp = await http.delete(uri).timeout(const Duration(seconds: 10));

      if (!mounted) return;

      if (resp.statusCode == 200) {
        await _fetchDashboardSummary();

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Data penerima berhasil dihapus.'),
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Gagal menghapus data penerima (kode ${resp.statusCode}).',
            ),
          ),
        );
      }
    } on TimeoutException {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Timeout saat menghapus data penerima.'),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal menghapus data penerima: $e'),
        ),
      );
    }
  }

  // =========================
  // FETCH JENIS BANTUAN
  // =========================
  Future<void> _fetchJenisBantuanFromFirebase() async {
    setState(() {
      _isLoadingJenis = true;
    });

    try {
      final uri = Uri.parse('$rtdbBaseUrl/jenis_bantuan.json');
      final resp = await http.get(uri).timeout(const Duration(seconds: 10));

      if (!mounted) return;

      if (resp.statusCode != 200 || resp.body == 'null') {
        setState(() {
          _jenisList = [];
        });
        return;
      }

      final Map<String, dynamic> data = jsonDecode(resp.body);
      final List<_JenisBantuanItem> list = [];

      data.forEach((key, value) {
        if (value is! Map) return;

        final nama =
            (value['nama_jenis'] ?? value['nama'] ?? '').toString().trim();
        final kategori = (value['kategori'] ?? '').toString().trim();

        list.add(
          _JenisBantuanItem(
            id: key,
            nama: nama,
            kategori: kategori,
          ),
        );
      });

      list.sort((a, b) => a.nama.toLowerCase().compareTo(b.nama.toLowerCase()));

      setState(() {
        _jenisList = list;
      });

      // Sinkronkan pilihan jenis untuk filter dashboard agar sesuai database
      final names = _jenisList.map((e) => e.nama.trim()).where((e) => e.isNotEmpty).toSet().toList()
        ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));

      _jenisOptions
        ..clear()
        ..add('Semua')
        ..addAll(names.isEmpty ? ['Atensi', 'PKH', 'Sembako', 'PBI', 'Rastra'] : names);

      if (!_jenisOptions.contains(_selectedJenis)) {
        _selectedJenis = 'Semua';
      }
    } on TimeoutException {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Timeout saat mengambil data jenis bantuan.'),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal mengambil data jenis bantuan: $e')),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isLoadingJenis = false;
        });
      }
    }
  }

  void _openJenisForm({_JenisBantuanItem? item}) {
    setState(() {
      _isJenisFormOpen = true;
      if (item == null) {
        _editingJenisId = null;
        _namaJenisC.text = '';
        _selectedKategoriJenis = _kategoriOptions.first;
      } else {
        _editingJenisId = item.id;
        _namaJenisC.text = item.nama;
        // kalau kategori di DB tidak masuk list standar, tetap pakai isi dari DB
        _selectedKategoriJenis =
            item.kategori.isNotEmpty ? item.kategori : _kategoriOptions.first;
      }
    });
  }

  void _closeJenisForm() {
    if (_isSavingJenis) return;
    setState(() {
      _isJenisFormOpen = false;
      _editingJenisId = null;
      _namaJenisC.clear();
      _selectedKategoriJenis = _kategoriOptions.first;
    });
  }

  Future<void> _submitJenisBantuan() async {
    final nama = _namaJenisC.text.trim();
    final kategori = _selectedKategoriJenis.trim();

    if (nama.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Nama jenis bantuan wajib diisi.')),
      );
      return;
    }

    setState(() {
      _isSavingJenis = true;
    });

    try {
      final Map<String, dynamic> payload = {
        'nama_jenis': nama,
        'kategori': kategori,
      };

      http.Response resp;
      if (_editingJenisId == null) {
        final uri = Uri.parse('$rtdbBaseUrl/jenis_bantuan.json');
        resp = await http
            .post(uri, body: jsonEncode(payload))
            .timeout(const Duration(seconds: 10));
      } else {
        final uri =
            Uri.parse('$rtdbBaseUrl/jenis_bantuan/$_editingJenisId.json');
        resp = await http
            .patch(uri, body: jsonEncode(payload))
            .timeout(const Duration(seconds: 10));
      }

      if (!mounted) return;

      if (resp.statusCode == 200) {
        await _fetchJenisBantuanFromFirebase();
        _closeJenisForm();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(_editingJenisId == null
                ? 'Jenis bantuan berhasil ditambahkan.'
                : 'Jenis bantuan berhasil diperbarui.'),
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content:
                Text('Gagal menyimpan jenis bantuan (kode ${resp.statusCode}).'),
          ),
        );
      }
    } on TimeoutException {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Timeout saat menyimpan jenis bantuan.'),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal menyimpan jenis bantuan: $e')),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isSavingJenis = false;
        });
      }
    }
  }

  Future<void> _hapusJenisBantuan(_JenisBantuanItem item) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Hapus Jenis Bantuan'),
        content: Text(
          'Anda yakin ingin menghapus jenis bantuan "${item.nama}"? Tindakan ini tidak dapat dibatalkan.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Batal'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    try {
      final uri = Uri.parse('$rtdbBaseUrl/jenis_bantuan/${item.id}.json');
      final resp = await http.delete(uri).timeout(const Duration(seconds: 10));

      if (!mounted) return;

      if (resp.statusCode == 200) {
        await _fetchJenisBantuanFromFirebase();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Jenis bantuan telah dihapus.')),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
                'Gagal menghapus jenis bantuan (kode ${resp.statusCode}).'),
          ),
        );
      }
    } on TimeoutException {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Timeout saat menghapus jenis bantuan.'),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal menghapus jenis bantuan: $e')),
      );
    }
  }

  // ==========================================================
// PROFIL (UBAH PASSWORD) - HELPERS
// ==========================================================
  void _resetPasswordForm() {
    setState(() {
      _pwdNowC.clear();
      _pwdNewC.clear();
      _pwdConfirmC.clear();
      _obscureNow = true;
      _obscureNew = true;
      _obscureConfirm = true;
    });
  }

  Future<void> _savePasswordPetugas() async {
    if (_isSavingPassword) return;

    final nowPwd = _pwdNowC.text.trim();
    final newPwd = _pwdNewC.text.trim();
    final confirmPwd = _pwdConfirmC.text.trim();

    if (nowPwd.isEmpty || newPwd.isEmpty || confirmPwd.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Semua field password wajib diisi.')),
      );
      return;
    }

    if (newPwd.length < 8) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Password baru minimal 8 karakter.')),
      );
      return;
    }

    if (newPwd != confirmPwd) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Konfirmasi password tidak sama.')),
      );
      return;
    }

    setState(() => _isSavingPassword = true);

    try {
      final user = FirebaseAuth.instance.currentUser;

      if (user == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('User belum login (FirebaseAuth null).')),
        );
        return;
      }

      final email = user.email;
      if (email == null || email.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Akun ini tidak memiliki email. Tidak bisa re-auth untuk ubah password.'),
          ),
        );
        return;
      }

      // Re-authentication wajib sebelum update password
      final cred = EmailAuthProvider.credential(
        email: email,
        password: nowPwd,
      );

      await user.reauthenticateWithCredential(cred);
      await user.updatePassword(newPwd);

      if (!mounted) return;

      _resetPasswordForm();

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Password berhasil diperbarui.')),
      );
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;

      String msg = 'Gagal memperbarui password.';
      if (e.code == 'wrong-password') msg = 'Password saat ini salah.';
      if (e.code == 'weak-password') msg = 'Password baru terlalu lemah.';
      if (e.code == 'requires-recent-login') msg = 'Silakan login ulang, lalu coba lagi.';
      if (e.code == 'user-mismatch' || e.code == 'user-not-found') msg = 'Akun tidak valid.';
      if (e.code == 'invalid-credential') msg = 'Credential tidak valid.';

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(msg)),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal memperbarui password: $e')),
      );
    } finally {
      if (mounted) setState(() => _isSavingPassword = false);
    }
  }


  // =========================
  // BUILD
  // =========================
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
      body: SafeArea(child: _buildBody()),
    );
  }

  // =========================
  // TOP BAR (dengan profil bisa diklik)
  // =========================
  Widget _buildTopBar(BuildContext context) {
    final initial = (widget.nama.isNotEmpty ? widget.nama[0] : 'P').toUpperCase();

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
            const SizedBox(width: 8),
            InkWell(
              borderRadius: BorderRadius.circular(22),
              onTap: () => _openProfileMenuSheet(),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 16,
                      backgroundColor: const Color(0xFFE9F2FF),
                      child: Text(
                        initial,
                        style: const TextStyle(
                          color: Color(0xFF1565C0),
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    const Icon(Icons.keyboard_arrow_down_rounded, color: Color(0xFF0E2A47)),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 10),
          ],
        ),
      ),
    );
  }

  void _openProfileMenuSheet() {
    showModalBottomSheet<void>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 44,
                  height: 5,
                  decoration: BoxDecoration(
                    color: Colors.black12,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
                const SizedBox(height: 12),
                ListTile(
                  leading: const Icon(Icons.person_rounded, color: Color(0xFF1565C0)),
                  title: const Text('Profil'),
                  subtitle: Text(widget.username),
                  onTap: () {
                    Navigator.pop(ctx);
                    setState(() => _selectedMenuIndex = 3);
                  },
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.logout_rounded, color: Colors.red),
                  title: const Text('Log Out'),
                  onTap: () {
                    Navigator.pop(ctx);
                    Navigator.of(context).pushNamedAndRemoveUntil('/login', (r) => false);
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  // =========================
  // DRAWER PETUGAS (profil bisa diklik + menu profil)
  // =========================
  Widget _buildDrawer(BuildContext context) {
    final initial = (widget.nama.isNotEmpty ? widget.nama[0] : 'P').toUpperCase();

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
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                child: InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: () {
                    setState(() => _selectedMenuIndex = 3);
                    Navigator.pop(context);
                  },
                  child: Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.08),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: Colors.white.withOpacity(0.10)),
                    ),
                    child: Row(
                      children: [
                        CircleAvatar(
                          radius: 24,
                          backgroundColor: Colors.white,
                          child: Text(
                            initial,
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
                              Text(
                                widget.nama,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 15,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'Petugas • ${widget.username}',
                                style: const TextStyle(
                                  color: Colors.white70,
                                  fontSize: 12,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                        const Icon(Icons.chevron_right_rounded, color: Colors.white70),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              _drawerMenuItem(
                icon: Icons.dashboard_rounded,
                label: 'Dashboard',
                selected: _selectedMenuIndex == 0,
                onTap: () {
                  setState(() => _selectedMenuIndex = 0);
                  Navigator.pop(context);
                },
              ),
              _drawerMenuItem(
                icon: Icons.people_rounded,
                label: 'Data Penerima',
                selected: _selectedMenuIndex == 1,
                onTap: () {
                  setState(() => _selectedMenuIndex = 1);
                  Navigator.pop(context);
                },
              ),
              _drawerMenuItem(
                icon: Icons.card_giftcard_rounded,
                label: 'Jenis Bantuan',
                selected: _selectedMenuIndex == 2,
                onTap: () {
                  setState(() => _selectedMenuIndex = 2);
                  Navigator.pop(context);
                },
              ),
              _drawerMenuItem(
                icon: Icons.person_rounded,
                label: 'Profil',
                selected: _selectedMenuIndex == 3,
                onTap: () {
                  setState(() => _selectedMenuIndex = 3);
                  Navigator.pop(context);
                },
              ),
              const Spacer(),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                child: InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () {
                    Navigator.pop(context);
                    Navigator.of(context)
                        .pushNamedAndRemoveUntil('/login', (r) => false);
                  },
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.08),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Row(
                      children: [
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
  // BODY
  // =========================
  Widget _buildBody() {
    switch (_selectedMenuIndex) {
      case 0:
        return _buildDashboardContent();
      case 1:
        return _buildDataPenerimaPage();
      case 2:
        return _buildJenisBantuanPage();
      case 3:
        return _buildProfilePage();
      default:
        return const SizedBox.shrink();
    }
  }

  // =========================
  // PROFIL PAGE (versi Petugas)
  // =========================

    Widget _buildProfilePage() {
      final initial = (widget.nama.isNotEmpty ? widget.nama[0] : 'P').toUpperCase();

      Widget pwdField({
        required String label,
        required TextEditingController controller,
        required bool obscure,
        required VoidCallback onToggle,
        required String hint,
      }) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: Color(0xFF0E2A47),
              ),
            ),
            const SizedBox(height: 6),
            TextField(
              controller: controller,
              obscureText: obscure,
              decoration: InputDecoration(
                hintText: hint,
                hintStyle: const TextStyle(fontSize: 12, color: Colors.black38),
                filled: true,
                fillColor: const Color(0xFFF7F8FC),
                contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: Color(0xFFE0E3EC)),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: Color(0xFFE0E3EC)),
                ),
                suffixIcon: IconButton(
                  onPressed: onToggle,
                  icon: Icon(
                    obscure ? Icons.visibility_off_rounded : Icons.visibility_rounded,
                    color: Colors.black45,
                  ),
                ),
              ),
              style: const TextStyle(fontSize: 13),
            ),
          ],
        );
      }

      return SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Profil',
              style: TextStyle(
                color: Color(0xFF0E2A47),
                fontSize: 22,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              'Petugas dapat memperbarui password akun untuk keamanan.',
              style: TextStyle(
                color: Colors.black54,
                fontSize: 13,
              ),
            ),
            const SizedBox(height: 16),

            // ===== CARD IDENTITAS (BIRU) =====
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF0E2A47), Color(0xFF1565C0)],
                  begin: Alignment.centerLeft,
                  end: Alignment.centerRight,
                ),
                borderRadius: BorderRadius.circular(18),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.08),
                    blurRadius: 12,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  CircleAvatar(
                    radius: 26,
                    backgroundColor: Colors.white,
                    child: Text(
                      initial,
                      style: const TextStyle(
                        color: Color(0xFF0E2A47),
                        fontWeight: FontWeight.w800,
                        fontSize: 18,
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.nama,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '@${widget.username}',
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 12,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            _chipInfo(
                              icon: Icons.badge_rounded,
                              text: 'Jabatan: petugas',
                            ),
                            _chipInfo(
                              icon: Icons.verified_user_rounded,
                              text: 'Status: Aktif',
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  InkWell(
                    onTap: _fetchDashboardSummary,
                    borderRadius: BorderRadius.circular(14),
                    child: Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.16),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: Colors.white.withOpacity(0.18)),
                      ),
                      child: const Icon(Icons.refresh_rounded, color: Colors.white),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 14),

            // ===== CARD UBAH PASSWORD =====
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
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
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Ubah Password',
                    style: TextStyle(
                      color: Color(0xFF0E2A47),
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Masukkan password saat ini, lalu buat password baru.',
                    style: TextStyle(
                      color: Colors.black54,
                      fontSize: 12,
                    ),
                  ),
                  const SizedBox(height: 14),

                  pwdField(
                    label: 'Password Saat Ini',
                    controller: _pwdNowC,
                    obscure: _obscureNow,
                    onToggle: () => setState(() => _obscureNow = !_obscureNow),
                    hint: 'Masukkan password saat ini',
                  ),
                  const SizedBox(height: 12),

                  pwdField(
                    label: 'Password Baru',
                    controller: _pwdNewC,
                    obscure: _obscureNew,
                    onToggle: () => setState(() => _obscureNew = !_obscureNew),
                    hint: 'Minimal 8 karakter',
                  ),
                  const SizedBox(height: 12),

                  pwdField(
                    label: 'Konfirmasi Password Baru',
                    controller: _pwdConfirmC,
                    obscure: _obscureConfirm,
                    onToggle: () => setState(() => _obscureConfirm = !_obscureConfirm),
                    hint: 'Ulangi password baru',
                  ),
                  const SizedBox(height: 16),

                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: _isSavingPassword ? null : _resetPasswordForm,
                          style: OutlinedButton.styleFrom(
                            foregroundColor: const Color(0xFF0E2A47),
                            side: const BorderSide(color: Color(0xFFE0E3EC)),
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(24),
                            ),
                            textStyle: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          child: const Text('Reset Form'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: _isSavingPassword ? null : _savePasswordPetugas,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF1565C0),
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(24),
                            ),
                            textStyle: const TextStyle(fontWeight: FontWeight.w800),
                          ),
                          icon: _isSavingPassword
                              ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                            ),
                          )
                              : const Icon(Icons.lock_reset_rounded, size: 18),
                          label: Text(_isSavingPassword ? 'Menyimpan...' : 'Simpan Password'),
                        ),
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

// chip kecil seperti gaya atasan
    Widget _chipInfo({required IconData icon, required String text}) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.16),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: Colors.white.withOpacity(0.18)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: Colors.white),
            const SizedBox(width: 6),
            Text(
              text,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      );
    }

  // =========================
  // DASHBOARD PETUGAS
  // =========================
  Widget _buildDashboardContent() {
    final size = MediaQuery.of(context).size;
    final bool isWide = size.width >= 900;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Dashboard Petugas',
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
          if (_isLoadingSummary)
            const Center(child: CircularProgressIndicator())
          else
            (isWide
                ? Row(
                    children: [
                      Expanded(child: _statCardTotalPenerima()),
                      const SizedBox(width: 12),
                      Expanded(child: _statCardJenisBantuan()),
                    ],
                  )
                : Column(
                    children: [
                      _statCardTotalPenerima(),
                      const SizedBox(height: 12),
                      _statCardJenisBantuan(),
                    ],
                  )),
          const SizedBox(height: 20),
          _buildFilterRow(),
          const SizedBox(height: 20),
          isWide
              ? Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: _cardBarChart()),
                    const SizedBox(width: 16),
                    Expanded(child: _cardLineChart()),
                  ],
                )
              : Column(
                  children: [
                    _cardBarChart(),
                    const SizedBox(height: 16),
                    _cardLineChart(),
                  ],
                ),
        ],
      ),
    );
  }

  Widget _statCardTotalPenerima() {
    final label = _selectedJenis == 'Semua'
        ? 'Total Penerima ($_selectedYear)'
        : 'Total Penerima ($_selectedYear • $_selectedJenis)';

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 18),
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
              color: const Color(0xFFE9F2FF),
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Icon(
              Icons.groups_rounded,
              color: Color(0xFF1565C0),
              size: 26,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    color: Color(0xFF0E2A47),
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 4),
                Text(
                  '$_totalPenerima',
                  style: const TextStyle(
                    color: Color(0xFF1565C0),
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
          const Icon(
            Icons.person_outline_rounded,
            color: Color(0xFFB0B4C5),
          ),
        ],
      ),
    );
  }

  Widget _statCardJenisBantuan() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 18),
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
              color: const Color(0xFFFFF0E0),
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Icon(
              Icons.card_giftcard_rounded,
              color: Color(0xFFEF6C00),
              size: 26,
            ),
          ),
          const SizedBox(width: 12),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Jenis Bantuan Aktif',
                style: TextStyle(
                  color: Color(0xFF0E2A47),
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '$_jenisBantuanAktif',
                style: const TextStyle(
                  color: Color(0xFFEF6C00),
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const Spacer(),
          const Icon(
            Icons.menu_rounded,
            color: Color(0xFFB0B4C5),
          ),
        ],
      ),
    );
  }

  // =========================
  // FILTER BAR (Tahun + Jenis Bantuan) DASHBOARD
  // =========================
  Widget _buildFilterRow() {
    return Container(
      padding: const EdgeInsets.all(14),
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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Tahun',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF0E2A47),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF7F8FC),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: const Color(0xFFE0E3EC)),
                      ),
                      child: DropdownButton<int>(
                        value: _yearOptions.contains(_selectedYear)
                            ? _selectedYear
                            : (_yearOptions.isEmpty ? DateTime.now().year : _yearOptions.first),
                        isExpanded: true,
                        underline: const SizedBox(),
                        icon: const Icon(
                          Icons.keyboard_arrow_down_rounded,
                          size: 20,
                        ),
                        style: const TextStyle(
                          fontSize: 13,
                          color: Color(0xFF0E2A47),
                        ),
                        onChanged: (v) {
                          if (v == null) return;
                          setState(() => _selectedYear = v);
                        },
                        items: _yearOptions
                            .map(
                              (y) => DropdownMenuItem(
                                value: y,
                                child: Text('$y'),
                              ),
                            )
                            .toList(),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Jenis Bantuan',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF0E2A47),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF7F8FC),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: const Color(0xFFE0E3EC)),
                      ),
                      child: DropdownButton<String>(
                        value: _jenisOptions.contains(_selectedJenis) ? _selectedJenis : 'Semua',
                        isExpanded: true,
                        underline: const SizedBox(),
                        icon: const Icon(
                          Icons.keyboard_arrow_down_rounded,
                          size: 20,
                        ),
                        style: const TextStyle(
                          fontSize: 13,
                          color: Color(0xFF0E2A47),
                        ),
                        onChanged: (v) {
                          if (v == null) return;
                          setState(() => _selectedJenis = v);
                        },
                        items: _jenisOptions
                            .map(
                              (j) => DropdownMenuItem(
                                value: j,
                                child: Text(j),
                              ),
                            )
                            .toList(),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerRight,
            child: ElevatedButton(
              onPressed: () {
                setState(() {
                  _recomputeDashboardAnalytics();
                });
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      'Filter diterapkan: Tahun $_selectedYear, Jenis Bantuan $_selectedJenis',
                    ),
                  ),
                );
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF1565C0),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 10),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(24),
                ),
              ),
              child: const Text(
                'Terapkan',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // =========================
  // BAR CHART (REAL DATA)
  // =========================
  Widget _cardBarChart() {
    final barData = _barData;

    return Container(
      padding: const EdgeInsets.all(14),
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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Penerima per Kecamatan — $_selectedYear',
            style: const TextStyle(
              color: Color(0xFF0E2A47),
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            _selectedJenis == 'Semua'
                ? 'Jumlah penerima di setiap kecamatan.'
                : 'Jumlah penerima ($_selectedJenis) di setiap kecamatan.',
            style: const TextStyle(
              color: Colors.black45,
              fontSize: 11,
            ),
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 220,
            child: barData.isEmpty
                ? const Center(
                    child: Text(
                      'Belum ada data untuk filter ini.',
                      style: TextStyle(color: Colors.black54, fontSize: 12),
                    ),
                  )
                : BarChart(
                    BarChartData(
                      maxY: _barMaxY,
                      barGroups: [
                        for (int i = 0; i < barData.length; i++)
                          BarChartGroupData(
                            x: i,
                            barRods: [
                              BarChartRodData(
                                toY: barData.values.elementAt(i),
                                borderRadius: BorderRadius.circular(4),
                              ),
                            ],
                          ),
                      ],
                      gridData: FlGridData(show: true, drawVerticalLine: false),
                      borderData: FlBorderData(show: false),
                      titlesData: FlTitlesData(
                        leftTitles: AxisTitles(
                          sideTitles: SideTitles(
                            showTitles: true,
                            reservedSize: 28,
                            interval: 1,
                            getTitlesWidget: (value, meta) => Text(
                              value.toInt().toString(),
                              style: const TextStyle(fontSize: 10),
                            ),
                          ),
                        ),
                        bottomTitles: AxisTitles(
                          sideTitles: SideTitles(
                            showTitles: true,
                            getTitlesWidget: (value, meta) {
                              final index = value.toInt();
                              if (index < 0 || index >= barData.length) {
                                return const SizedBox.shrink();
                              }
                              final text = barData.keys.elementAt(index);
                              return Padding(
                                padding: const EdgeInsets.only(top: 6),
                                child: Text(
                                  text,
                                  style: const TextStyle(fontSize: 10),
                                ),
                              );
                            },
                          ),
                        ),
                        topTitles:
                            const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                        rightTitles:
                            const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                      ),
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  // =========================
  // LINE CHART (REAL DATA)
  // =========================
  Widget _cardLineChart() {
    final List<double> monthly = _monthlyData;

    return Container(
      padding: const EdgeInsets.all(14),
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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Tren Bulanan ($_selectedYear)',
            style: const TextStyle(
              color: Color(0xFF0E2A47),
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            _selectedJenis == 'Semua'
                ? 'Pergerakan jumlah penerima per bulan.'
                : 'Pergerakan jumlah penerima ($_selectedJenis) per bulan.',
            style: const TextStyle(
              color: Colors.black45,
              fontSize: 11,
            ),
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 220,
            child: LineChart(
              LineChartData(
                minY: 0,
                maxY: _lineMaxY,
                gridData: FlGridData(show: true),
                borderData: FlBorderData(show: false),
                titlesData: FlTitlesData(
                  leftTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 28,
                      interval: 1,
                      getTitlesWidget: (value, meta) => Text(
                        value.toInt().toString(),
                        style: const TextStyle(fontSize: 10),
                      ),
                    ),
                  ),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      interval: 1,
                      getTitlesWidget: (value, meta) {
                        const labels = [
                          'Jan',
                          'Feb',
                          'Mar',
                          'Apr',
                          'Mei',
                          'Jun',
                          'Jul',
                          'Agu',
                          'Sep',
                          'Okt',
                          'Nov',
                          'Des',
                        ];
                        final idx = value.toInt();
                        if (idx < 0 || idx >= labels.length) {
                          return const SizedBox.shrink();
                        }
                        return Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text(
                            labels[idx],
                            style: const TextStyle(fontSize: 10),
                          ),
                        );
                      },
                    ),
                  ),
                  topTitles:
                      const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  rightTitles:
                      const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                ),
                lineBarsData: [
                  LineChartBarData(
                    isCurved: true,
                    barWidth: 3,
                    isStrokeCapRound: true,
                    spots: [
                      for (int i = 0; i < monthly.length; i++)
                        FlSpot(i.toDouble(), monthly[i]),
                    ],
                    dotData: FlDotData(show: true),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // =========================
  // DATA PENERIMA PAGE
  // =========================
  Widget _buildDataPenerimaPage() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Data Penerima',
            style: TextStyle(
              color: Color(0xFF0E2A47),
              fontSize: 22,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'Petugas dapat meninjau dan mengelola data penerima bantuan.',
            style: TextStyle(
              color: Colors.black54,
              fontSize: 13,
            ),
          ),
          const SizedBox(height: 16),

          // FILTER CARD
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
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
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Tahun',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF0E2A47),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Container(
                            padding:
                                const EdgeInsets.symmetric(horizontal: 12),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF7F8FC),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: const Color(0xFFE0E3EC),
                              ),
                            ),
                            child: DropdownButton<String>(
                              value: _filterYearOptions.contains(_filterYear) ? _filterYear : 'Semua',
                              isExpanded: true,
                              underline: const SizedBox(),
                              icon: const Icon(
                                Icons.keyboard_arrow_down_rounded,
                                size: 20,
                              ),
                              style: const TextStyle(
                                fontSize: 13,
                                color: Color(0xFF0E2A47),
                              ),
                              onChanged: (v) {
                                if (v == null) return;
                                setState(() {
                                  _filterYear = v;
                                });
                              },
                              items: _filterYearOptions
                                  .map(
                                    (y) => DropdownMenuItem(
                                      value: y,
                                      child: Text(y),
                                    ),
                                  )
                                  .toList(),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Bulan',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF0E2A47),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Container(
                            padding:
                                const EdgeInsets.symmetric(horizontal: 12),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF7F8FC),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: const Color(0xFFE0E3EC),
                              ),
                            ),
                            child: DropdownButton<String>(
                              value: _filterMonth,
                              isExpanded: true,
                              underline: const SizedBox(),
                              icon: const Icon(
                                Icons.keyboard_arrow_down_rounded,
                                size: 20,
                              ),
                              style: const TextStyle(
                                fontSize: 13,
                                color: Color(0xFF0E2A47),
                              ),
                              onChanged: (v) {
                                if (v == null) return;
                                setState(() {
                                  _filterMonth = v;
                                });
                              },
                              items: _filterMonthOptions
                                  .map(
                                    (m) => DropdownMenuItem(
                                      value: m,
                                      child: Text(m),
                                    ),
                                  )
                                  .toList(),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                const Text(
                  'NIK',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF0E2A47),
                  ),
                ),
                const SizedBox(height: 6),
                TextField(
                  controller: _nikSearchC,
                  decoration: InputDecoration(
                    hintText: 'Cari NIK...',
                    hintStyle: const TextStyle(
                      fontSize: 13,
                      color: Colors.black45,
                    ),
                    filled: true,
                    fillColor: const Color(0xFFF7F8FC),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: const BorderSide(
                        color: Color(0xFFE0E3EC),
                      ),
                    ),
                    prefixIcon: const Icon(
                      Icons.search_rounded,
                      size: 18,
                      color: Colors.black38,
                    ),
                  ),
                  style: const TextStyle(fontSize: 13),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    ElevatedButton(
                      onPressed: _applyFiltersPenerima,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF1565C0),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 20,
                          vertical: 10,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(24),
                        ),
                      ),
                      child: const Text(
                        'Terapkan',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    OutlinedButton(
                      onPressed: _resetFiltersPenerima,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFF0E2A47),
                        side: const BorderSide(color: Color(0xFFE0E3EC)),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 18,
                          vertical: 10,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(24),
                        ),
                        textStyle: const TextStyle(fontSize: 13),
                      ),
                      child: const Text('Reset'),
                    ),
                  ],
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          // BUTTON BAR
          Align(
            alignment: Alignment.centerRight,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 360),
              child: Row(
                children: [
                  Expanded(
                    child: _buildActionButton(
                      onPressed: _isImportingCsv ? null : _importCsv,
                      icon: Icons.upload_file_rounded,
                      label: _isImportingCsv ? 'Mengimpor...' : 'Impor CSV',
                      background: const Color(0xFF2E7D32),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _buildActionButton(
                      onPressed: _isExportingPdf ? null : _exportPdfPenerima,
                      icon: Icons.picture_as_pdf_outlined,
                      label: _isExportingPdf ? 'Mencetak...' : 'Cetak PDF',
                      background: const Color(0xFFD32F2F),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _buildActionButton(
                      onPressed: _tambahPenerima,
                      icon: Icons.person_add_alt_1_rounded,
                      label: 'Tambah',
                      background: const Color(0xFF1565C0),
                    ),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 10),

          // TABEL
          _isLoadingPenerima
              ? const Center(
                  child: Padding(
                    padding: EdgeInsets.only(top: 40),
                    child: CircularProgressIndicator(),
                  ),
                )
              : _filteredPenerima.isEmpty
                  ? const Padding(
                      padding: EdgeInsets.only(top: 32),
                      child: Center(
                        child: Text(
                          'Belum ada data penerima sesuai filter.',
                          style: TextStyle(
                            color: Colors.black54,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    )
                  : Container(
                      width: double.infinity,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(18),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.04),
                            blurRadius: 8,
                            offset: const Offset(0, 3),
                          ),
                        ],
                        border: Border.all(
                          color: const Color(0xFFE0E3EC),
                          width: 0.7,
                        ),
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(18),
                        child: SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: DataTable(
                            headingRowColor: MaterialStateProperty.all(
                              const Color(0xFFF5F7FB),
                            ),
                            dividerThickness: 0.5,
                            columnSpacing: 28,
                            headingRowHeight: 42,
                            dataRowMinHeight: 40,
                            dataRowMaxHeight: 56,
                            columns: const [
                              DataColumn(
                                label: Padding(
                                  padding: EdgeInsets.symmetric(horizontal: 4),
                                  child: Text(
                                    'NIK',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: Color(0xFF0E2A47),
                                    ),
                                  ),
                                ),
                              ),
                              DataColumn(
                                label: Padding(
                                  padding: EdgeInsets.symmetric(horizontal: 4),
                                  child: Text(
                                    'Nama',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: Color(0xFF0E2A47),
                                    ),
                                  ),
                                ),
                              ),
                              DataColumn(
                                label: Padding(
                                  padding: EdgeInsets.symmetric(horizontal: 4),
                                  child: Text(
                                    'Kecamatan',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: Color(0xFF0E2A47),
                                    ),
                                  ),
                                ),
                              ),
                              DataColumn(
                                label: Padding(
                                  padding: EdgeInsets.symmetric(horizontal: 4),
                                  child: Text(
                                    'Tanggal',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: Color(0xFF0E2A47),
                                    ),
                                  ),
                                ),
                              ),
                              DataColumn(
                                label: Padding(
                                  padding: EdgeInsets.symmetric(horizontal: 4),
                                  child: Text(
                                    'Aksi',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: Color(0xFF0E2A47),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                            rows: _filteredPenerima.asMap().entries.map((entry) {
                              final idx = entry.key;
                              final p = entry.value;
                              final tanggalStr = p.tanggal == null
                                  ? '-'
                                  : _dateFormat.format(p.tanggal!);
                              final bool isEven = idx % 2 == 0;

                              return DataRow(
                                color: MaterialStateProperty.resolveWith(
                                  (states) => isEven
                                      ? Colors.white
                                      : const Color(0xFFFDFDFE),
                                ),
                                cells: [
                                  DataCell(
                                    Padding(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 4),
                                      child: Text(
                                        p.nik,
                                        style: const TextStyle(
                                          fontSize: 11,
                                          color: Color(0xFF1565C0),
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                  ),
                                  DataCell(
                                    Padding(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 4),
                                      child: Text(
                                        p.nama,
                                        style: const TextStyle(
                                          fontSize: 11,
                                        ),
                                      ),
                                    ),
                                  ),
                                  DataCell(
                                    Padding(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 4),
                                      child: Text(
                                        p.kecamatan,
                                        style: const TextStyle(
                                          fontSize: 11,
                                        ),
                                      ),
                                    ),
                                  ),
                                  DataCell(
                                    Padding(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 4),
                                      child: Text(
                                        tanggalStr,
                                        style: const TextStyle(
                                          fontSize: 11,
                                        ),
                                      ),
                                    ),
                                  ),
                                  DataCell(
                                    Padding(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 4),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          // ===== BUTTON EDIT =====
                                          TextButton(
                                            onPressed: () => _editPenerima(p),
                                            style: TextButton.styleFrom(
                                              backgroundColor:
                                                  const Color(0xFFE3F2FD),
                                              foregroundColor:
                                                  const Color(0xFF1565C0),
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                horizontal: 10,
                                                vertical: 6,
                                              ),
                                              minimumSize: Size.zero,
                                              tapTargetSize: MaterialTapTargetSize
                                                  .shrinkWrap,
                                              shape: RoundedRectangleBorder(
                                                borderRadius:
                                                    BorderRadius.circular(20),
                                              ),
                                              textStyle: const TextStyle(
                                                fontSize: 11,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                            child: const Text('Edit'),
                                          ),
                                          const SizedBox(width: 4),

                                          // ===== BUTTON HAPUS =====
                                          TextButton(
                                            onPressed: () => _hapusPenerima(p),
                                            style: TextButton.styleFrom(
                                              backgroundColor:
                                                  const Color(0xFFFFEBEE),
                                              foregroundColor:
                                                  const Color(0xFFD32F2F),
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                horizontal: 10,
                                                vertical: 6,
                                              ),
                                              minimumSize: Size.zero,
                                              tapTargetSize: MaterialTapTargetSize
                                                  .shrinkWrap,
                                              shape: RoundedRectangleBorder(
                                                borderRadius:
                                                    BorderRadius.circular(20),
                                              ),
                                              textStyle: const TextStyle(
                                                fontSize: 11,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                            child: const Text('Hapus'),
                                          ),
                                          const SizedBox(width: 4),

                                          // ===== BUTTON DETAIL (tetap seperti semula) =====
                                          TextButton(
                                            onPressed: () {
                                              Navigator.of(context).push(
                                                MaterialPageRoute(
                                                  builder: (_) =>
                                                      DetailPenerimaPage(
                                                    penerima: p,
                                                  ),
                                                ),
                                              );
                                            },
                                            style: TextButton.styleFrom(
                                              backgroundColor:
                                                  const Color(0xFF1565C0),
                                              foregroundColor: Colors.white,
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                horizontal: 12,
                                                vertical: 6,
                                              ),
                                              minimumSize: Size.zero,
                                              tapTargetSize: MaterialTapTargetSize
                                                  .shrinkWrap,
                                              shape: RoundedRectangleBorder(
                                                borderRadius:
                                                    BorderRadius.circular(20),
                                              ),
                                              textStyle: const TextStyle(
                                                fontSize: 11,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                            child: const Text('Detail'),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                              );
                            }).toList(),
                          ),
                        ),
                      ),
                    ),
        ],
      ),
    );
  }

  // =========================
  // JENIS BANTUAN PAGE
  // =========================
  Widget _buildJenisBantuanPage() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Jenis Bantuan',
            style: TextStyle(
              color: Color(0xFF0E2A47),
              fontSize: 22,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'Kelola daftar jenis bantuan yang digunakan pada data penerima.',
            style: TextStyle(
              color: Colors.black54,
              fontSize: 13,
            ),
          ),
          const SizedBox(height: 16),

          // Tombol Tambah
          Align(
            alignment: Alignment.centerRight,
            child: ElevatedButton.icon(
              onPressed: () => _openJenisForm(),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF1565C0),
                foregroundColor: Colors.white,
                padding:
                    const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(24),
                ),
                textStyle: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text('Tambah Jenis'),
            ),
          ),

          // Form Tambah / Edit
          if (_isJenisFormOpen) ...[
            const SizedBox(height: 16),
            Container(
              width: double.infinity,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.06),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Column(
                children: [
                  // header biru
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 12),
                    decoration: const BoxDecoration(
                      color: Color(0xFF1565C0),
                      borderRadius: BorderRadius.only(
                        topLeft: Radius.circular(18),
                        topRight: Radius.circular(18),
                      ),
                    ),
                    child: Center(
                      child: Text(
                        _editingJenisId == null
                            ? 'Tambah Jenis Bantuan'
                            : 'Edit Jenis Bantuan',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Padding(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 4),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Nama Jenis *',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF0E2A47),
                          ),
                        ),
                        const SizedBox(height: 6),
                        TextField(
                          controller: _namaJenisC,
                          decoration: InputDecoration(
                            hintText: 'Contoh: Atensi, PKH, Sembako...',
                            hintStyle: const TextStyle(
                              fontSize: 13,
                              color: Colors.black38,
                            ),
                            filled: true,
                            fillColor: const Color(0xFFF7F8FC),
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 10,
                            ),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                              borderSide: const BorderSide(
                                color: Color(0xFFE0E3EC),
                              ),
                            ),
                          ),
                          style: const TextStyle(fontSize: 13),
                        ),
                        const SizedBox(height: 12),
                        const Text(
                          'Kategori',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF0E2A47),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF7F8FC),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: const Color(0xFFE0E3EC),
                            ),
                          ),
                          child: DropdownButton<String>(
                            value: _kategoriOptions.contains(_selectedKategoriJenis)
                                ? _selectedKategoriJenis
                                : _kategoriOptions.first,
                            isExpanded: true,
                            underline: const SizedBox(),
                            icon: const Icon(
                              Icons.keyboard_arrow_down_rounded,
                              size: 20,
                            ),
                            style: const TextStyle(
                              fontSize: 13,
                              color: Color(0xFF0E2A47),
                            ),
                            onChanged: (v) {
                              if (v == null) return;
                              setState(() {
                                _selectedKategoriJenis = v;
                              });
                            },
                            items: _kategoriOptions
                                .map(
                                  (k) => DropdownMenuItem(
                                    value: k,
                                    child: Text(k),
                                  ),
                                )
                                .toList(),
                          ),
                        ),
                        const SizedBox(height: 18),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            TextButton(
                              onPressed: _isSavingJenis ? null : _closeJenisForm,
                              style: TextButton.styleFrom(
                                foregroundColor: const Color(0xFFD32F2F),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 18,
                                  vertical: 10,
                                ),
                              ),
                              child: const Text(
                                'Batalkan',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            ElevatedButton(
                              onPressed:
                                  _isSavingJenis ? null : _submitJenisBantuan,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFF1565C0),
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 20,
                                  vertical: 10,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(24),
                                ),
                              ),
                              child: _isSavingJenis
                                  ? const SizedBox(
                                      height: 16,
                                      width: 16,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        valueColor:
                                            AlwaysStoppedAnimation<Color>(
                                                Colors.white),
                                      ),
                                    )
                                  : const Text(
                                      'Simpan',
                                      style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],

          const SizedBox(height: 16),

          // TABEL JENIS BANTUAN
          _isLoadingJenis
              ? const Center(
                  child: Padding(
                    padding: EdgeInsets.only(top: 24),
                    child: CircularProgressIndicator(),
                  ),
                )
              : _jenisList.isEmpty
                  ? const Padding(
                      padding: EdgeInsets.only(top: 24),
                      child: Center(
                        child: Text(
                          'Belum ada data jenis bantuan.',
                          style: TextStyle(
                            color: Colors.black54,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    )
                  : Container(
                      width: double.infinity,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(18),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.05),
                            blurRadius: 8,
                            offset: const Offset(0, 3),
                          ),
                        ],
                      ),
                      child: Column(
                        children: [
                          // header
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 16, vertical: 10),
                            decoration: const BoxDecoration(
                              color: Color(0xFFF5F7FB),
                              borderRadius: BorderRadius.only(
                                topLeft: Radius.circular(18),
                                topRight: Radius.circular(18),
                              ),
                            ),
                            child: const Row(
                              children: [
                                Expanded(
                                  flex: 1,
                                  child: Text(
                                    'No',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: Color(0xFF0E2A47),
                                    ),
                                  ),
                                ),
                                Expanded(
                                  flex: 3,
                                  child: Text(
                                    'Nama Jenis',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: Color(0xFF0E2A47),
                                    ),
                                  ),
                                ),
                                Expanded(
                                  flex: 3,
                                  child: Text(
                                    'Kategori',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: Color(0xFF0E2A47),
                                    ),
                                  ),
                                ),
                                Expanded(
                                  flex: 3,
                                  child: Text(
                                    'Aksi',
                                    textAlign: TextAlign.right,
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: Color(0xFF0E2A47),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const Divider(
                            height: 0,
                            thickness: 0.6,
                            color: Color(0xFFE0E3EC),
                          ),
                          ListView.separated(
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            itemCount: _jenisList.length,
                            separatorBuilder: (_, __) => const Divider(
                              height: 0,
                              thickness: 0.4,
                              color: Color(0xFFE8EAF2),
                            ),
                            itemBuilder: (ctx, index) {
                              final item = _jenisList[index];
                              return Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 10,
                                ),
                                child: Row(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.center,
                                  children: [
                                    Expanded(
                                      flex: 1,
                                      child: Text(
                                        '${index + 1}',
                                        style: const TextStyle(
                                          fontSize: 12,
                                        ),
                                      ),
                                    ),
                                    Expanded(
                                      flex: 3,
                                      child: Text(
                                        item.nama,
                                        style: const TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                    ),
                                    Expanded(
                                      flex: 3,
                                      child: Text(
                                        item.kategori,
                                        style: const TextStyle(
                                          fontSize: 12,
                                        ),
                                      ),
                                    ),
                                    Expanded(
                                      flex: 3,
                                      child: Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.end,
                                        children: [
                                          TextButton(
                                            onPressed: () =>
                                                _openJenisForm(item: item),
                                            style: TextButton.styleFrom(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                horizontal: 6,
                                                vertical: 4,
                                              ),
                                              minimumSize: Size.zero,
                                              tapTargetSize:
                                                  MaterialTapTargetSize
                                                      .shrinkWrap,
                                            ),
                                            child: const Text(
                                              'Edit',
                                              style: TextStyle(
                                                fontSize: 12,
                                                color: Color(0xFF1565C0),
                                              ),
                                            ),
                                          ),
                                          const SizedBox(width: 4),
                                          TextButton(
                                            onPressed: () =>
                                                _hapusJenisBantuan(item),
                                            style: TextButton.styleFrom(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                horizontal: 6,
                                                vertical: 4,
                                              ),
                                              minimumSize: Size.zero,
                                              tapTargetSize:
                                                  MaterialTapTargetSize
                                                      .shrinkWrap,
                                            ),
                                            child: const Text(
                                              'Hapus',
                                              style: TextStyle(
                                                fontSize: 12,
                                                color: Color(0xFFD32F2F),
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
                        ],
                      ),
                    ),
        ],
      ),
    );
  }
}

// =========================
// MODEL & DETAIL PAGE
// =========================
class _PenerimaItem {
  final String nik;
  final String nama;
  final String kecamatan;
  final String alamat;
  final String rtRw;
  final DateTime? tanggal;
  final List<_BantuanInfo> bantuan;

  _PenerimaItem({
    required this.nik,
    required this.nama,
    required this.kecamatan,
    required this.alamat,
    this.rtRw = '', // default kosong supaya pemanggil lama tetap aman
    required this.tanggal,
    required this.bantuan,
  });
}

class _BantuanInfo {
  final String nama;
  final String periode;

  _BantuanInfo({
    required this.nama,
    required this.periode,
  });
}

class _JenisBantuanItem {
  final String id; // key di Firebase RTDB
  final String nama;
  final String kategori;

  _JenisBantuanItem({
    required this.id,
    required this.nama,
    required this.kategori,
  });
}

class DetailPenerimaPage extends StatelessWidget {
  final _PenerimaItem penerima;

  const DetailPenerimaPage({super.key, required this.penerima});

  @override
  Widget build(BuildContext context) {
    final DateFormat fmt = DateFormat('dd/MM/yyyy');
    final String tanggalStr =
        penerima.tanggal == null ? '-' : fmt.format(penerima.tanggal!);

    // Master jenis bantuan – disamakan dengan Atasan
    const List<String> masterJenisBantuan = [
      'Atensi',
      'PKH',
      'sembako',
      'PBI',
      'Rastra',
    ];

    // Map jenis yang benar-benar diterima penerima (key = nama lowerCase)
    final Map<String, String> periodeByJenisLower = {};
    for (final b in penerima.bantuan) {
      final key = b.nama.toLowerCase();
      // kalau ada duplikat, cukup ambil yang terakhir
      periodeByJenisLower[key] = (b.periode.isEmpty) ? '-' : b.periode;
    }

    // Bentuk list bantuan lengkap:
    // - kalau ada di data penerima -> periode asli
    // - kalau tidak ada -> periode '-'
    final List<_BantuanInfo> bantuanDisplay = masterJenisBantuan.map((jb) {
      final key = jb.toLowerCase();
      final String periode = periodeByJenisLower[key] ?? '-';
      return _BantuanInfo(
        nama: jb,
        periode: periode,
      );
    }).toList();

    // Bagi menjadi dua kolom (kiri & kanan) seperti di Atasan
    final List<_BantuanInfo> left = [];
    final List<_BantuanInfo> right = [];
    for (int i = 0; i < bantuanDisplay.length; i++) {
      if (i.isEven) {
        left.add(bantuanDisplay[i]);
      } else {
        right.add(bantuanDisplay[i]);
      }
    }

    return Scaffold(
      backgroundColor: const Color(0xFFF5F6FA),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        iconTheme: const IconThemeData(color: Color(0xFF0E2A47)),
        title: const Text(
          'Detail Penerima',
          style: TextStyle(
            color: Color(0xFF0E2A47),
            fontSize: 16,
            fontWeight: FontWeight.w600,
          ),
        ),
        centerTitle: true,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // ===== CARD DATA UTAMA =====
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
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
                child: Column(
                  children: [
                    _detailField(label: 'NIK', value: penerima.nik),
                    const SizedBox(height: 10),
                    _detailField(label: 'Nama', value: penerima.nama),
                    const SizedBox(height: 10),
                    _detailField(
                      label: 'Kecamatan',
                      value: penerima.kecamatan,
                    ),
                    const SizedBox(height: 10),
                    _detailField(
                      label: 'RT/RW',
                      value: penerima.rtRw.isEmpty ? '-' : penerima.rtRw,
                    ),
                    const SizedBox(height: 10),
                    _detailField(label: 'Alamat', value: penerima.alamat),
                    const SizedBox(height: 10),
                    _detailField(label: 'Tanggal', value: tanggalStr),
                  ],
                ),
              ),

              const SizedBox(height: 20),

              // ===== CARD JENIS BANTUAN (gaya Atasan) =====
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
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
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Daftar Jenis Bantuan :',
                      style: TextStyle(
                        color: Color(0xFF0E2A47),
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children:
                                left.map((b) => _bantuanEntry(b)).toList(),
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children:
                                right.map((b) => _bantuanEntry(b)).toList(),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ==== FIELD DETAIL (NIK, Nama, dst.) – sama gaya dengan Atasan ====
  Widget _detailField({required String label, required String value}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 12,
            color: Colors.black54,
          ),
        ),
        const SizedBox(height: 4),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: const Color(0xFFF7F8FC),
            borderRadius: BorderRadius.circular(10),
            border: const Border.fromBorderSide(
              BorderSide(color: Color(0xFFE0E3EC)),
            ),
          ),
          child: Text(
            value,
            style: const TextStyle(
              fontSize: 13,
              color: Color(0xFF0E2A47),
            ),
          ),
        ),
      ],
    );
  }

  // ==== ENTRY JENIS BANTUAN – "Ya/Tidak" + Periode (atau '-') ====
  Widget _bantuanEntry(_BantuanInfo b) {
    final bool statusYa = b.periode != '-' && b.periode.trim().isNotEmpty;
    final Color statusColor =
        statusYa ? const Color(0xFF2E7D32) : const Color(0xFFC62828);
    final String statusText = statusYa ? 'Ya' : 'Tidak';

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            b.nama,
            style: const TextStyle(
              fontWeight: FontWeight.w600,
              fontSize: 13,
              color: Color(0xFF0E2A47),
            ),
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              const Text(
                'Status : ',
                style: TextStyle(fontSize: 12),
              ),
              Text(
                statusText,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: statusColor,
                ),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Row(
            children: [
              const Text(
                'Periode : ',
                style: TextStyle(fontSize: 12),
              ),
              Text(
                b.periode,
                style: const TextStyle(
                  fontSize: 12,
                  color: Colors.black87,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ===================================================================
// HALAMAN TAMBAH PENERIMA (VERSI ANDROID / MOBILE)
// ===================================================================
class TambahPenerimaPage extends StatefulWidget {
  final bool isEdit;
  final String? nikToEdit;

  const TambahPenerimaPage({
    super.key,
    this.isEdit = false,
    this.nikToEdit,
  });

  @override
  State<TambahPenerimaPage> createState() => _TambahPenerimaPageState();
}

class _TambahPenerimaPageState extends State<TambahPenerimaPage> {
  final _formKey = GlobalKey<FormState>();

  final TextEditingController _nikC = TextEditingController();
  final TextEditingController _namaC = TextEditingController();
  final TextEditingController _rtRwC = TextEditingController();
  final TextEditingController _alamatC = TextEditingController();
  final TextEditingController _tanggalC = TextEditingController();

  String? _selectedKecamatan;
  String? _selectedKelurahan;
  DateTime? _selectedDate;

  bool _isSaving = false;
  bool _isLoadingExisting = false;

  final DateFormat _dateFormat = DateFormat('dd/MM/yyyy');

  bool get _isEdit => widget.isEdit;

  // Map Kecamatan -> Kelurahan
  static const Map<String, List<String>> _kelurahanByKecamatan = {
    'Bacukiki': [
      'Galung Maloang',
      'Lemoe',
      'Lompoe',
      'Watang Bacukiki',
    ],
    'Bacukiki Barat': [
      'Bumi Harapan',
      'Cappa Galung',
      'Kampung Baru',
      'Lumpue',
      'Sumpang Minangae',
      'Tiro Sompe',
    ],
    'Soreang': [
      'Bukit Harapan',
      'Bukit Indah',
      'Kampung Pisang',
      'Lakessi',
      'Ujung Baru',
      'Ujung Lare',
      'Watang Soreang',
    ],
    'Ujung': [
      'Labukkang',
      'Lappade',
      'Mallusetasi',
      'Ujung Bulu',
      'Ujung Sabbang',
    ],
  };

  // Jenis bantuan (checkbox)
  final Map<String, bool> _jenisSelected = {
    'Atensi': false,
    'PKH': false,
    'sembako': false,
    'PBI': false,
    'Rastra': false,
  };

  List<String> get _currentKelurahanOptions {
    if (_selectedKecamatan == null) return [];
    return _kelurahanByKecamatan[_selectedKecamatan] ?? [];
  }

  @override
  void initState() {
    super.initState();
    if (_isEdit && widget.nikToEdit != null) {
      _nikC.text = widget.nikToEdit!;
      _loadExistingData();
    }
  }

  @override
  void dispose() {
    _nikC.dispose();
    _namaC.dispose();
    _rtRwC.dispose();
    _alamatC.dispose();
    _tanggalC.dispose();
    super.dispose();
  }

  Future<void> _loadExistingData() async {
    setState(() {
      _isLoadingExisting = true;
    });

    try {
      final uri = Uri.parse('$rtdbBaseUrl/penerima/${widget.nikToEdit}.json');
      final resp = await http.get(uri).timeout(const Duration(seconds: 10));

      if (!mounted) return;

      if (resp.statusCode == 200 && resp.body != 'null') {
        final data = jsonDecode(resp.body) as Map<String, dynamic>;

        _namaC.text = (data['nama'] ?? '').toString();
        _selectedKecamatan = (data['kecamatan'] ?? '').toString().isEmpty
            ? null
            : (data['kecamatan'] as String);
        _selectedKelurahan = (data['kelurahan'] ?? '').toString().isEmpty
            ? null
            : (data['kelurahan'] as String);
        _rtRwC.text = (data['rt_rw'] ?? '').toString();
        _alamatC.text = (data['alamat'] ?? '').toString();

        final tanggalRaw = (data['tanggal'] ?? '').toString();
        if (tanggalRaw.isNotEmpty) {
          try {
            _selectedDate = DateTime.parse(tanggalRaw);
            _tanggalC.text = _dateFormat.format(_selectedDate!);
          } catch (_) {}
        }

        final List<dynamic> jenisRaw =
            (data['jenis_bantuan'] as List?) ?? <dynamic>[];
        final Set<String> jenisLower =
            jenisRaw.map((e) => e.toString().toLowerCase()).toSet();

        _jenisSelected.updateAll(
          (key, value) => jenisLower.contains(key.toLowerCase()),
        );

        setState(() {});
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Gagal memuat data penerima untuk edit (kode ${resp.statusCode}).',
            ),
          ),
        );
      }
    } on TimeoutException {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Timeout saat memuat data penerima.'),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal memuat data penerima: $e'),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isLoadingExisting = false;
        });
      }
    }
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final firstDate = DateTime(now.year - 5);
    final lastDate = DateTime(now.year + 1);

    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate ?? now,
      firstDate: firstDate,
      lastDate: lastDate,
      helpText: 'Pilih Tanggal Menerima Bantuan',
      cancelText: 'Batal',
      confirmText: 'Pilih',
    );

    if (picked != null) {
      setState(() {
        _selectedDate = picked;
        _tanggalC.text = _dateFormat.format(picked);
      });
    }
  }

  void _onKecamatanChanged(String? value) {
    setState(() {
      _selectedKecamatan = value;
      _selectedKelurahan = null;
    });
  }

  void _onKelurahanChanged(String? value) {
    setState(() {
      _selectedKelurahan = value;
    });
  }

  Widget _buildTextField({
    required String label,
    required TextEditingController controller,
    String? hint,
    TextInputType keyboardType = TextInputType.text,
    String? Function(String?)? validator,
    bool readOnly = false,
    VoidCallback? onTap,
    Widget? suffixIcon,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: Color(0xFF0E2A47),
          ),
        ),
        const SizedBox(height: 6),
        TextFormField(
          controller: controller,
          readOnly: readOnly,
          onTap: onTap,
          keyboardType: keyboardType,
          validator: validator,
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: const TextStyle(
              fontSize: 13,
              color: Colors.black38,
            ),
            filled: true,
            fillColor: const Color(0xFFF7F8FC),
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(color: Color(0xFFE0E3EC)),
            ),
            suffixIcon: suffixIcon,
          ),
          style: const TextStyle(fontSize: 13),
        ),
      ],
    );
  }

  Widget _buildDropdownField<T>({
    required String label,
    required T? value,
    required List<T> options,
    required String hint,
    required void Function(T?) onChanged,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: Color(0xFF0E2A47),
          ),
        ),
        const SizedBox(height: 6),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: const Color(0xFFF7F8FC),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: const Color(0xFFE0E3EC),
            ),
          ),
          child: DropdownButton<T>(
            value: value,
            isExpanded: true,
            underline: const SizedBox(),
            icon: const Icon(
              Icons.keyboard_arrow_down_rounded,
              size: 20,
            ),
            hint: Text(
              hint,
              style: const TextStyle(
                fontSize: 13,
                color: Colors.black38,
              ),
            ),
            style: const TextStyle(
              fontSize: 13,
              color: Color(0xFF0E2A47),
            ),
            onChanged: onChanged,
            items: options
                .map(
                  (opt) => DropdownMenuItem<T>(
                    value: opt,
                    child: Text(opt.toString()),
                  ),
                )
                .toList(),
          ),
        ),
      ],
    );
  }

  Widget _buildCheckbox(String label) {
    return CheckboxListTile(
      value: _jenisSelected[label] ?? false,
      onChanged: (v) {
        setState(() {
          _jenisSelected[label] = v ?? false;
        });
      },
      dense: true,
      contentPadding: EdgeInsets.zero,
      controlAffinity: ListTileControlAffinity.leading,
      title: Text(
        label,
        style: const TextStyle(fontSize: 13),
      ),
    );
  }

  Future<void> _savePenerima() async {
    if (_isSaving) return;

    if (!_formKey.currentState!.validate()) {
      return;
    }

    if (_selectedKecamatan == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Silakan pilih kecamatan.')),
      );
      return;
    }

    if (_selectedKelurahan == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Silakan pilih kelurahan.')),
      );
      return;
    }

    if (_selectedDate == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Silakan pilih tanggal penerimaan.')),
      );
      return;
    }

    final selectedJenis =
        _jenisSelected.entries.where((e) => e.value).map((e) => e.key).toList();

    if (selectedJenis.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Pilih minimal satu jenis bantuan.')),
      );
      return;
    }

    final nik = _nikC.text.trim();
    final nama = _namaC.text.trim();
    final alamat = _alamatC.text.trim();
    final rtRw = _rtRwC.text.trim();

    setState(() {
      _isSaving = true;
    });

    try {
      final uri = Uri.parse('$rtdbBaseUrl/penerima/$nik.json');
      final payload = {
        'nama': nama,
        'kecamatan': _selectedKecamatan,
        'kelurahan': _selectedKelurahan,
        'alamat': alamat,
        'rt_rw': rtRw,
        'tanggal': _selectedDate!.toIso8601String(),
        'jenis_bantuan': selectedJenis,
      };

      final resp = await http
          .put(uri, body: jsonEncode(payload))
          .timeout(const Duration(seconds: 10));

      if (!mounted) return;

      if (resp.statusCode == 200) {
        final String msg = _isEdit
            ? 'Data penerima berhasil diperbarui.'
            : 'Data penerima berhasil ditambahkan.';

        await showDialog<void>(
          context: context,
          builder: (ctx) {
            return AlertDialog(
              shape:
                  RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              contentPadding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.check_circle_rounded,
                    color: _isEdit
                        ? const Color(0xFF1565C0)
                        : const Color(0xFF2E7D32),
                    size: 48,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    msg,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF0E2A47),
                    ),
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(ctx).pop(),
                  child: const Text('Tutup'),
                ),
              ],
            );
          },
        );

        Navigator.of(context).pop(true);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content:
                Text('Gagal menyimpan data penerima (kode ${resp.statusCode}).'),
          ),
        );
      }
    } on TimeoutException {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Timeout saat menyimpan data penerima.'),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal menyimpan data penerima: $e'),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isSaving = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final String appBarTitle = _isEdit ? 'Edit Penerima' : 'Tambah Penerima';
    final String headerTitle = _isEdit ? 'Edit Penerima' : 'Tambah Penerima';
    final String submitLabel = _isEdit ? 'Simpan Perubahan' : 'Tambahkan';

    return Scaffold(
      backgroundColor: const Color(0xFFF5F6FA),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        iconTheme: const IconThemeData(color: Color(0xFF0E2A47)),
        title: Text(
          appBarTitle,
          style: const TextStyle(
            color: Color(0xFF0E2A47),
            fontSize: 16,
            fontWeight: FontWeight.w600,
          ),
        ),
        centerTitle: true,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Container(
            width: double.infinity,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.06),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Column(
              children: [
                // Header biru
                Container(
                  width: double.infinity,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                  decoration: const BoxDecoration(
                    color: Color(0xFF1565C0),
                    borderRadius: BorderRadius.only(
                      topLeft: Radius.circular(18),
                      topRight: Radius.circular(18),
                    ),
                  ),
                  child: Center(
                    child: Text(
                      headerTitle,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                        fontSize: 16,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  child: _isLoadingExisting
                      ? const Padding(
                          padding: EdgeInsets.symmetric(vertical: 40),
                          child: Center(
                            child: CircularProgressIndicator(),
                          ),
                        )
                      : Form(
                          key: _formKey,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              // NIK (1 field 1 baris)
                              _buildTextField(
                                label: 'NIK *',
                                controller: _nikC,
                                hint: 'Masukkan NIK',
                                keyboardType: TextInputType.number,
                                readOnly: _isEdit,
                                validator: (v) {
                                  if (v == null || v.trim().isEmpty) {
                                    return 'NIK wajib diisi';
                                  }
                                  if (v.trim().length < 8) {
                                    return 'NIK tidak valid';
                                  }
                                  return null;
                                },
                              ),
                              const SizedBox(height: 12),

                              // Nama Lengkap (1 field 1 baris)
                              _buildTextField(
                                label: 'Nama Lengkap *',
                                controller: _namaC,
                                hint: 'Masukkan nama',
                                validator: (v) {
                                  if (v == null || v.trim().isEmpty) {
                                    return 'Nama wajib diisi';
                                  }
                                  return null;
                                },
                              ),
                              const SizedBox(height: 12),

                              // Kecamatan (1 field 1 baris)
                              _buildDropdownField<String>(
                                label: 'Kecamatan *',
                                value: _selectedKecamatan,
                                options: _kelurahanByKecamatan.keys.toList(),
                                hint: '-- Pilih Kecamatan --',
                                onChanged: (v) => _onKecamatanChanged(v),
                              ),
                              const SizedBox(height: 12),

                              // Kelurahan (1 field 1 baris)
                              _buildDropdownField<String>(
                                label: 'Kelurahan *',
                                value: _selectedKelurahan,
                                options: _currentKelurahanOptions,
                                hint: '-- Pilih Kelurahan --',
                                onChanged: (v) => _onKelurahanChanged(v),
                              ),
                              const SizedBox(height: 12),

                              // RT/RW (1 field 1 baris)
                              _buildTextField(
                                label: 'RT/RW',
                                controller: _rtRwC,
                                hint: '001/002',
                              ),
                              const SizedBox(height: 12),

                              // Alamat lengkap (1 field 1 baris)
                              _buildTextField(
                                label: 'Alamat lengkap',
                                controller: _alamatC,
                                hint: 'Nama jalan, nomor rumah...',
                              ),
                              const SizedBox(height: 12),

                              // Jenis bantuan (checkbox)
                              const Text(
                                'Jenis Bantuan *',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: Color(0xFF0E2A47),
                                ),
                              ),
                              const SizedBox(height: 6),
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(
                                    child: Column(
                                      children: [
                                        _buildCheckbox('Atensi'),
                                        _buildCheckbox('PKH'),
                                        _buildCheckbox('sembako'),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      children: [
                                        _buildCheckbox('PBI'),
                                        _buildCheckbox('Rastra'),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),

                              // Tanggal
                              _buildTextField(
                                label: 'Tanggal *',
                                controller: _tanggalC,
                                hint: 'mm/dd/yyyy',
                                readOnly: true,
                                onTap: _pickDate,
                                validator: (v) {
                                  if (v == null || v.trim().isEmpty) {
                                    return 'Tanggal wajib diisi';
                                  }
                                  return null;
                                },
                                suffixIcon: const Icon(
                                  Icons.calendar_today_rounded,
                                  size: 18,
                                  color: Colors.black45,
                                ),
                              ),
                              const SizedBox(height: 18),

                              // Tombol aksi
                              Row(
                                mainAxisAlignment: MainAxisAlignment.end,
                                children: [
                                  TextButton(
                                    onPressed: _isSaving
                                        ? null
                                        : () => Navigator.of(context).pop(false),
                                    style: TextButton.styleFrom(
                                      foregroundColor: const Color(0xFFD32F2F),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 18,
                                        vertical: 10,
                                      ),
                                    ),
                                    child: const Text(
                                      'Batalkan',
                                      style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  ElevatedButton(
                                    onPressed: _isSaving ? null : _savePenerima,
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: const Color(0xFF1565C0),
                                      foregroundColor: Colors.white,
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 22,
                                        vertical: 10,
                                      ),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(24),
                                      ),
                                    ),
                                    child: _isSaving
                                        ? const SizedBox(
                                            height: 16,
                                            width: 16,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                              valueColor:
                                                  AlwaysStoppedAnimation<Color>(
                                                      Colors.white),
                                            ),
                                          )
                                        : Text(
                                            submitLabel,
                                            style: const TextStyle(
                                              fontSize: 13,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                            ],
                          ),
                        ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';

// ===== PDF =====
import 'package:pdf/widgets.dart' as pw;
import 'package:pdf/pdf.dart';
import 'package:printing/printing.dart';

const String rtdbBaseUrl = 'https://bansos-app-a91b8-default-rtdb.firebaseio.com';

class AtasanDashboardPage extends StatefulWidget {
  final String nama;
  final String username;

  const AtasanDashboardPage({
    super.key,
    required this.nama,
    required this.username,
  });

  @override
  State<AtasanDashboardPage> createState() => _AtasanDashboardPageState();
}

class _AtasanDashboardPageState extends State<AtasanDashboardPage> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();

  int _selectedMenuIndex = 0; // 0=Dashboard,1=Data Penerima,2=Kelola Akun Petugas,3=Profil
  int _selectedYear = 2025;

  final List<int> _yearOptions = [2023, 2024, 2025];

  // =========================
  // MASTER JENIS BANTUAN (ambil dari Firebase)
  // =========================
  List<String> _masterJenisBantuan = [
    'Atensi',
    'PKH',
    'Sembako',
    'PBI',
    'Rastra',
    'Yapi',
  ];
  bool _isLoadingMasterJenis = false;

  // =========================
  // DASHBOARD (DINAMIS, BUKAN DUMMY)
  // =========================
  bool _isLoadingDashboard = false;
  int _dashTotalPenerima = 0;
  int _dashJenisBantuanAktif = 0;

  Map<String, double> _dashKecamatanCounts = {}; // Bar
  List<double> _dashMonthlyCounts = List<double>.filled(12, 0); // Line
  Map<String, int> _dashJenisCounts = {}; // Pie

  // =========================
  // STATE DATA PENERIMA
  // =========================
  final DateFormat _dateFormat = DateFormat('dd/MM/yyyy');

  final TextEditingController _nikSearchC = TextEditingController();
  String _filterYear = 'Semua';
  String _filterMonth = 'Semua';

  final List<String> _filterYearOptions = ['Semua', '2023', '2024', '2025'];
  final List<String> _filterMonthOptions = [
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

  bool _isLoadingPenerima = false;
  List<_PenerimaItem> _allPenerima = [];
  List<_PenerimaItem> _filteredPenerima = [];

  // =========================
  // STATE KELOLA AKUN PETUGAS
  // =========================
  bool _isLoadingPetugas = false;
  bool _isSavingPetugas = false;

  final TextEditingController _usernamePetugasC = TextEditingController();
  final TextEditingController _passwordPetugasC = TextEditingController();
  final TextEditingController _konfirmasiPetugasC = TextEditingController();
  final TextEditingController _jabatanPetugasC = TextEditingController();

  List<_PetugasUser> _listPetugas = [];

  // shared visibility password & konfirmasi
  bool _obscurePassword = true;

  // =========================
  // STATE PROFIL ATASAN
  // =========================
  static const String _defaultPassword = '12345678';

  bool _isLoadingProfile = false;
  bool _isSavingAtasanPassword = false;

  String _atasanJabatan = 'Atasan';
  String _atasanStatus = 'Aktif';
  String _atasanPasswordDb = '';

  final TextEditingController _currentPwAtasanC = TextEditingController();
  final TextEditingController _newPwAtasanC = TextEditingController();
  final TextEditingController _confirmPwAtasanC = TextEditingController();

  bool _obscureCurrentAtasan = true;
  bool _obscureNewAtasan = true;
  bool _obscureConfirmAtasan = true;

  @override
  void initState() {
    super.initState();

    _jabatanPetugasC.text = 'petugas'; // default jabatan input

    _fetchPetugasFromFirebase();
    _fetchAtasanProfileFromFirebase();

    // Ambil master jenis bantuan -> lalu penerima -> lalu dashboard tahun terpilih
    () async {
      await _fetchMasterJenisBantuanFromFirebase();
      await _fetchPenerimaFromFirebase();
      await _fetchDashboardYearData(_selectedYear);
    }();
  }

  @override
  void dispose() {
    _nikSearchC.dispose();
    _usernamePetugasC.dispose();
    _passwordPetugasC.dispose();
    _konfirmasiPetugasC.dispose();
    _jabatanPetugasC.dispose();

    _currentPwAtasanC.dispose();
    _newPwAtasanC.dispose();
    _confirmPwAtasanC.dispose();

    super.dispose();
  }

  // ✅ build()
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
        child: _buildBody(),
      ),
    );
  }

  // =========================
  // MASTER JENIS BANTUAN DARI RTDB: /jenis_bantuan
  // =========================
  Future<void> _fetchMasterJenisBantuanFromFirebase() async {
    if (_isLoadingMasterJenis) return;

    setState(() => _isLoadingMasterJenis = true);

    try {
      final uri = Uri.parse('$rtdbBaseUrl/jenis_bantuan.json');
      final resp = await http.get(uri).timeout(const Duration(seconds: 10));
      if (resp.statusCode != 200 || resp.body == 'null') return;

      final dynamic raw = jsonDecode(resp.body);
      if (raw is! Map) return;

      final Set<String> names = {};
      raw.forEach((k, v) {
        if (v is Map) {
          final n = (v['nama'] ?? '').toString().trim();
          if (n.isNotEmpty) names.add(n);
        }
      });

      if (names.isEmpty) return;

      final List<String> list = names.toList();

      // urutan lebih “rapi” (fallback order), sisanya alfabet
      const preferOrder = ['Atensi', 'PKH', 'Sembako', 'PBI', 'Rastra', 'Yapi'];
      int idxOf(String s) {
        final i = preferOrder.indexWhere((x) => x.toLowerCase() == s.toLowerCase());
        return i < 0 ? 999 : i;
      }

      list.sort((a, b) {
        final ia = idxOf(a);
        final ib = idxOf(b);
        if (ia != ib) return ia.compareTo(ib);
        return a.toLowerCase().compareTo(b.toLowerCase());
      });

      if (!mounted) return;
      setState(() => _masterJenisBantuan = list);
    } catch (_) {
      // biarkan fallback list
    } finally {
      if (mounted) setState(() => _isLoadingMasterJenis = false);
    }
  }

  // =========================
  // CETAK PDF (SUDAH FUNGSI)
  // =========================
  Future<void> _exportPdf() async {
    if (_filteredPenerima.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Tidak ada data untuk dicetak.')),
      );
      return;
    }

    try {
      final doc = pw.Document();
      final now = DateTime.now();
      final printedAt = DateFormat('dd/MM/yyyy HH:mm').format(now);

      final filterNik = _nikSearchC.text.trim();
      final filterInfo =
          'Filter: Tahun=$_filterYear | Bulan=$_filterMonth | NIK=${filterNik.isEmpty ? '-' : filterNik}';

      doc.addPage(
        pw.MultiPage(
          pageFormat: PdfPageFormat.a4,
          margin: const pw.EdgeInsets.fromLTRB(24, 24, 24, 24),
          build: (ctx) {
            return [
              pw.Text(
                'Laporan Data Penerima Bantuan Sosial',
                style: pw.TextStyle(
                  fontSize: 16,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
              pw.SizedBox(height: 4),
              pw.Text('Dicetak: $printedAt', style: const pw.TextStyle(fontSize: 10)),
              pw.Text(filterInfo, style: const pw.TextStyle(fontSize: 10)),
              pw.SizedBox(height: 12),
              pw.Table.fromTextArray(
                headers: const ['No', 'NIK', 'Nama', 'Kecamatan', 'Tanggal', 'Jenis Bantuan'],
                headerStyle: pw.TextStyle(
                  fontWeight: pw.FontWeight.bold,
                  color: PdfColors.white,
                  fontSize: 10,
                ),
                headerDecoration: const pw.BoxDecoration(color: PdfColors.blueGrey800),
                cellStyle: const pw.TextStyle(fontSize: 9),
                cellAlignment: pw.Alignment.centerLeft,
                columnWidths: {
                  0: const pw.FixedColumnWidth(22),
                  1: const pw.FixedColumnWidth(92),
                  2: const pw.FixedColumnWidth(110),
                  3: const pw.FixedColumnWidth(80),
                  4: const pw.FixedColumnWidth(55),
                  5: const pw.FlexColumnWidth(),
                },
                data: List.generate(_filteredPenerima.length, (i) {
                  final p = _filteredPenerima[i];
                  final tanggalStr = p.tanggal == null ? '-' : _dateFormat.format(p.tanggal!);
                  final jenisAktif = p.bantuan.where((b) => b.statusYa).map((b) => b.nama).toList();
                  final jenisText = jenisAktif.isEmpty ? '-' : jenisAktif.join(', ');
                  return [
                    '${i + 1}',
                    p.nik,
                    p.nama,
                    p.kecamatan,
                    tanggalStr,
                    jenisText,
                  ];
                }),
              ),
            ];
          },
          footer: (ctx) => pw.Align(
            alignment: pw.Alignment.centerRight,
            child: pw.Text(
              'Hal ${ctx.pageNumber} / ${ctx.pagesCount}',
              style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700),
            ),
          ),
        ),
      );

      await Printing.layoutPdf(
        onLayout: (format) async => doc.save(),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal cetak PDF: $e')),
      );
    }
  }

  // =========================
  // AMBIL PROFIL ATASAN
  // =========================
  Future<void> _fetchAtasanProfileFromFirebase() async {
    setState(() {
      _isLoadingProfile = true;
    });

    try {
      final uri = Uri.parse('$rtdbBaseUrl/users/${widget.username}.json');
      final resp = await http.get(uri).timeout(const Duration(seconds: 10));

      if (resp.statusCode != 200 || resp.body == 'null') {
        setState(() {
          _atasanJabatan = 'Atasan';
          _atasanStatus = 'Aktif';
          _atasanPasswordDb = '';
        });
        return;
      }

      final dynamic raw = jsonDecode(resp.body);
      if (raw is! Map) return;

      final jab = (raw['jabatan'] ?? raw['role'] ?? 'Atasan').toString();
      String status = (raw['status'] ?? '').toString().trim();
      if (status.isEmpty) {
        final dynAktif = raw['aktif'] ?? raw['is_active'];
        if (dynAktif is bool) {
          status = dynAktif ? 'Aktif' : 'Nonaktif';
        } else {
          status = 'Aktif';
        }
      }

      setState(() {
        _atasanJabatan = jab.isEmpty ? 'Atasan' : jab;
        _atasanStatus = status;
        _atasanPasswordDb = (raw['password'] ?? '').toString();
      });
    } on TimeoutException {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Timeout saat mengambil profil atasan.')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal mengambil profil atasan: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isLoadingProfile = false;
        });
      }
    }
  }

  Future<void> _ubahPasswordAtasan() async {
    final current = _currentPwAtasanC.text;
    final newPw = _newPwAtasanC.text;
    final confirm = _confirmPwAtasanC.text;

    if (current.isEmpty || newPw.isEmpty || confirm.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Semua field password wajib diisi.')),
      );
      return;
    }

    if (newPw.length < 8) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Password baru minimal 8 karakter.')),
      );
      return;
    }

    if (newPw != confirm) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Konfirmasi password tidak cocok.')),
      );
      return;
    }

    if (_atasanPasswordDb.isEmpty) {
      await _fetchAtasanProfileFromFirebase();
    }

    if (_atasanPasswordDb.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Data akun atasan tidak ditemukan.')),
      );
      return;
    }

    if (current != _atasanPasswordDb) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Password saat ini salah.')),
      );
      return;
    }

    if (newPw == current) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Password baru harus berbeda.')),
      );
      return;
    }

    setState(() {
      _isSavingAtasanPassword = true;
    });

    try {
      final uri = Uri.parse('$rtdbBaseUrl/users/${widget.username}.json');
      final body = jsonEncode({'password': newPw});

      final resp = await http.patch(uri, body: body).timeout(const Duration(seconds: 10));

      if (resp.statusCode == 200) {
        if (!mounted) return;

        setState(() {
          _atasanPasswordDb = newPw;
        });

        _currentPwAtasanC.clear();
        _newPwAtasanC.clear();
        _confirmPwAtasanC.clear();

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Password berhasil diperbarui.')),
        );
      } else {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal memperbarui password (kode: ${resp.statusCode}).')),
        );
      }
    } on TimeoutException {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Timeout saat memperbarui password.')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal memperbarui password: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isSavingAtasanPassword = false;
        });
      }
    }
  }

  // =========================
  // AMBIL DATA PENERIMA DARI RTDB: /penerima
  // (Kompatibel dengan format flat di DB Anda)
  // =========================
  Future<void> _fetchPenerimaFromFirebase() async {
    setState(() {
      _isLoadingPenerima = true;
    });

    try {
      final uri = Uri.parse('$rtdbBaseUrl/penerima.json');
      final resp = await http.get(uri).timeout(const Duration(seconds: 10));

      if (resp.statusCode != 200 || resp.body == 'null') {
        setState(() {
          _allPenerima = [];
          _filteredPenerima = [];
        });
        return;
      }

      final dynamic decoded = jsonDecode(resp.body);
      if (decoded is! Map) {
        setState(() {
          _allPenerima = [];
          _filteredPenerima = [];
        });
        return;
      }

      final List<_PenerimaItem> list = [];

      decoded.forEach((nikKey, value) {
        if (value is! Map) return;

        // ===== value bisa:
        // 1) flat record: {alamat,nama,...}
        // 2) nested pushId map: { -push1:{...}, -push2:{...} }
        final Map<String, dynamic>? record = _pickLatestRecord(value);
        if (record == null) return;

        final alamat = (record['alamat'] ?? '').toString();
        final nama = (record['nama'] ?? '').toString();
        final kecamatan = (record['kecamatan'] ?? '').toString();
        final kelurahan = (record['kelurahan'] ?? '').toString();
        final tanggalRaw = (record['tanggal'] ?? '').toString();

        DateTime? tgl;
        if (tanggalRaw.isNotEmpty) {
          tgl = DateTime.tryParse(tanggalRaw);
        }

        int? bulan;
        int? tahun;

        final dynamic bulanRaw = record['bulan'];
        final dynamic tahunRaw = record['tahun'];

        if (bulanRaw is int) {
          bulan = bulanRaw;
        } else if (bulanRaw is String) {
          bulan = int.tryParse(bulanRaw);
        }

        if (tahunRaw is int) {
          tahun = tahunRaw;
        } else if (tahunRaw is String) {
          tahun = int.tryParse(tahunRaw);
        }

        // jenis_bantuan bisa List / Map / String
        final List<String> jenisList = _normalizeJenisBantuan(record['jenis_bantuan']);
        final Set<String> jenisLower = jenisList.map((e) => e.toLowerCase()).toSet();

        String buildPeriode() {
          const bulanLabel = [
            'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun', 'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des'
          ];

          if (bulan != null && tahun != null) {
            if (bulan! >= 1 && bulan! <= 12) {
              return '${bulanLabel[bulan! - 1].toUpperCase()} $tahun';
            }
            return '$tahun';
          }

          if (tgl != null) {
            return '${bulanLabel[tgl!.month - 1].toUpperCase()} ${tgl!.year}';
          }

          return '-';
        }

        final periodeText = buildPeriode();

        final bantuanList = _masterJenisBantuan.map((jb) {
          final isYes = jenisLower.contains(jb.toLowerCase());
          return _BantuanInfo(
            nama: jb,
            statusYa: isYes,
            periode: isYes ? periodeText : '-',
          );
        }).toList();

        list.add(
          _PenerimaItem(
            nik: nikKey.toString(),
            nama: nama,
            kecamatan: kecamatan,
            kelurahan: kelurahan,
            alamat: alamat,
            tanggal: tgl,
            bulan: bulan,
            tahun: tahun,
            bantuan: bantuanList,
          ),
        );
      });

      // sort terbaru dulu
      list.sort((a, b) {
        final ta = a.tanggal ?? DateTime.fromMillisecondsSinceEpoch(0);
        final tb = b.tanggal ?? DateTime.fromMillisecondsSinceEpoch(0);
        return tb.compareTo(ta);
      });

      setState(() {
        _allPenerima = list;
        _applyFilters();
      });
    } on TimeoutException {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Timeout saat mengambil data penerima.')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal mengambil data penerima: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isLoadingPenerima = false);
      }
    }
  }

  Map<String, dynamic>? _pickLatestRecord(Map valueMap) {
    // jika flat record (punya field tanggal/nama/jenis_bantuan) => langsung
    final hasFlatSignature =
        valueMap.containsKey('tanggal') || valueMap.containsKey('nama') || valueMap.containsKey('jenis_bantuan');
    if (hasFlatSignature) {
      return Map<String, dynamic>.from(valueMap as Map);
    }

    // jika nested pushId => ambil yang tanggal terbaru
    DateTime bestDate = DateTime.fromMillisecondsSinceEpoch(0);
    Map<String, dynamic>? best;

    valueMap.forEach((k, v) {
      if (v is Map) {
        final m = Map<String, dynamic>.from(v);
        final tRaw = (m['tanggal'] ?? '').toString();
        final dt = DateTime.tryParse(tRaw) ?? DateTime.fromMillisecondsSinceEpoch(0);
        if (dt.isAfter(bestDate)) {
          bestDate = dt;
          best = m;
        }
      }
    });

    return best;
  }

  List<String> _normalizeJenisBantuan(dynamic raw) {
    if (raw == null) return <String>[];

    if (raw is List) {
      return raw.map((e) => e.toString().trim()).where((e) => e.isNotEmpty).toList();
    }

    if (raw is Map) {
      return raw.values.map((e) => e.toString().trim()).where((e) => e.isNotEmpty).toList();
    }

    if (raw is String) {
      // kalau disimpan "A,B,C"
      return raw
          .split(',')
          .map((e) => e.toString().trim())
          .where((e) => e.isNotEmpty)
          .toList();
    }

    return <String>[];
  }

  void _applyFilters() {
    List<_PenerimaItem> result = List.of(_allPenerima);

    if (_filterYear != 'Semua') {
      final year = int.tryParse(_filterYear);
      if (year != null) {
        result = result.where((p) => p.tanggal != null && p.tanggal!.year == year).toList();
      }
    }

    if (_filterMonth != 'Semua') {
      final idx = _filterMonthOptions.indexOf(_filterMonth);
      if (idx > 0) {
        final month = idx; // Jan=1, ...
        result = result.where((p) => p.tanggal != null && p.tanggal!.month == month).toList();
      }
    }

    final nikQuery = _nikSearchC.text.trim();
    if (nikQuery.isNotEmpty) {
      result = result.where((p) => p.nik.contains(nikQuery)).toList();
    }

    setState(() => _filteredPenerima = result);
  }

  void _resetFilters() {
    setState(() {
      _filterYear = 'Semua';
      _filterMonth = 'Semua';
      _nikSearchC.clear();
    });
    _applyFilters();
  }

  // =========================
  // DASHBOARD YEAR DATA: ambil dari /penerima (flat) sesuai tahun terpilih
  // (Jika Anda nantinya ingin pakai penerima_periode, tinggal arahkan endpoint di sini)
  // =========================
  Future<void> _fetchDashboardYearData(int year) async {
    setState(() => _isLoadingDashboard = true);

    try {
      final uri = Uri.parse('$rtdbBaseUrl/penerima.json');
      final resp = await http.get(uri).timeout(const Duration(seconds: 10));

      if (resp.statusCode != 200 || resp.body == 'null') {
        setState(() {
          _dashTotalPenerima = 0;
          _dashJenisBantuanAktif = 0;
          _dashKecamatanCounts = {};
          _dashMonthlyCounts = List<double>.filled(12, 0);
          _dashJenisCounts = {};
        });
        return;
      }

      final dynamic decoded = jsonDecode(resp.body);
      if (decoded is! Map) return;

      // kumpulkan record yang match tahun (pakai field tahun atau tanggal.year)
      final Map<String, Map<String, dynamic>> byNik = {};

      decoded.forEach((nik, val) {
        if (val is! Map) return;

        final record = _pickLatestRecord(val);
        if (record == null) return;

        final int? tahunField = (record['tahun'] is int)
            ? record['tahun'] as int
            : int.tryParse((record['tahun'] ?? '').toString());

        final tRaw = (record['tanggal'] ?? '').toString();
        final dt = DateTime.tryParse(tRaw);

        final y = tahunField ?? dt?.year;
        if (y != year) return;

        byNik[nik.toString()] = record;
      });

      // total penerima (unique NIK)
      final total = byNik.length;

      // Bar: kecamatan
      final Map<String, int> kecCount = {};
      // Line: bulanan
      final List<double> monthly = List<double>.filled(12, 0);
      // Pie: jenis bantuan
      final Map<String, int> jenisCount = {};

      for (final jb in _masterJenisBantuan) {
        jenisCount[jb] = 0;
      }

      byNik.forEach((nik, record) {
        final kec = (record['kecamatan'] ?? '-').toString().trim();
        final kecKey = kec.isEmpty ? '-' : kec;
        kecCount[kecKey] = (kecCount[kecKey] ?? 0) + 1;

        // bulan
        final int? bulanField = (record['bulan'] is int)
            ? record['bulan'] as int
            : int.tryParse((record['bulan'] ?? '').toString());
        final tRaw = (record['tanggal'] ?? '').toString();
        final dt = DateTime.tryParse(tRaw);
        final m = bulanField ?? dt?.month;
        if (m != null && m >= 1 && m <= 12) {
          monthly[m - 1] += 1;
        }

        // jenis bantuan (count per jenis: jumlah penerima yang menerima jenis tsb)
        final jenisList = _normalizeJenisBantuan(record['jenis_bantuan']);
        final jenisLower = jenisList.map((e) => e.toLowerCase()).toSet();

        for (final jb in _masterJenisBantuan) {
          if (jenisLower.contains(jb.toLowerCase())) {
            jenisCount[jb] = (jenisCount[jb] ?? 0) + 1;
          }
        }

        // jika ada jenis bantuan yang tidak ada di master (biar tetap kebaca)
        for (final x in jenisList) {
          final known = _masterJenisBantuan.any((mjb) => mjb.toLowerCase() == x.toLowerCase());
          if (!known && x.trim().isNotEmpty) {
            jenisCount[x] = (jenisCount[x] ?? 0) + 1;
          }
        }
      });

      // aktif = yang count > 0
      jenisCount.removeWhere((k, v) => v <= 0);
      final aktifJenis = jenisCount.length;

      // sort kecamatan by count desc
      final kecEntries = kecCount.entries.toList()
        ..sort((a, b) {
          final c = b.value.compareTo(a.value);
          if (c != 0) return c;
          return a.key.toLowerCase().compareTo(b.key.toLowerCase());
        });

      final Map<String, double> bar = {
        for (final e in kecEntries) e.key: e.value.toDouble(),
      };

      if (!mounted) return;
      setState(() {
        _dashTotalPenerima = total;
        _dashJenisBantuanAktif = aktifJenis;
        _dashKecamatanCounts = bar;
        _dashMonthlyCounts = monthly;
        _dashJenisCounts = jenisCount;
      });
    } catch (_) {
      // biarkan state lama
    } finally {
      if (mounted) setState(() => _isLoadingDashboard = false);
    }
  }

  // =========================
  // FETCH DATA PETUGAS DARI RTDB: /users
  // (Filter benar: role/jabatan harus petugas)
  // =========================
  Future<void> _fetchPetugasFromFirebase() async {
    setState(() => _isLoadingPetugas = true);

    try {
      final uri = Uri.parse('$rtdbBaseUrl/users.json');
      final resp = await http.get(uri).timeout(const Duration(seconds: 10));

      if (resp.statusCode != 200 || resp.body == 'null') {
        setState(() => _listPetugas = []);
        return;
      }

      final dynamic decoded = jsonDecode(resp.body);
      if (decoded is! Map) {
        setState(() => _listPetugas = []);
        return;
      }

      final List<_PetugasUser> list = [];

      decoded.forEach((key, value) {
        if (value is! Map) return;

        final username = (value['username'] ?? key).toString();

        final role = (value['role'] ?? '').toString().trim();
        final jabatan = (value['jabatan'] ?? '').toString().trim();

        final roleLower = role.toLowerCase();
        final jabatanLower = jabatan.toLowerCase();

        // ✅ benar-benar hanya petugas:
        final isPetugas = roleLower == 'petugas' || jabatanLower == 'petugas';
        if (!isPetugas) return;

        // status bisa string/boolean/ga ada
        String status = (value['status'] ?? '').toString().trim();
        if (status.isEmpty) {
          final dynAktif = value['aktif'] ?? value['is_active'];
          if (dynAktif is bool) {
            status = dynAktif ? 'Aktif' : 'Nonaktif';
          } else {
            status = 'Aktif';
          }
        }

        final password = (value['password'] ?? '').toString();
        final jabatanDisplay = jabatan.isNotEmpty ? jabatan : (role.isNotEmpty ? role : 'petugas');

        list.add(
          _PetugasUser(
            key: key.toString(),
            username: username,
            jabatan: jabatanDisplay,
            status: status,
            password: password,
          ),
        );
      });

      setState(() => _listPetugas = list);
    } on TimeoutException {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Timeout saat mengambil data petugas.')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal mengambil data petugas: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoadingPetugas = false);
    }
  }

  Future<void> _tambahPetugas() async {
    final username = _usernamePetugasC.text.trim();
    final password = _passwordPetugasC.text;
    final konfirmasi = _konfirmasiPetugasC.text;
    final jabatan = _jabatanPetugasC.text.trim().isEmpty ? 'petugas' : _jabatanPetugasC.text.trim();

    if (username.isEmpty || password.isEmpty || konfirmasi.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Semua field wajib diisi.')),
      );
      return;
    }

    if (password != konfirmasi) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Konfirmasi password tidak cocok.')),
      );
      return;
    }

    setState(() => _isSavingPetugas = true);

    try {
      final exist = _listPetugas.any((p) => p.username.toLowerCase() == username.toLowerCase());
      if (exist) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Username sudah digunakan.')),
        );
        return;
      }

      final uri = Uri.parse('$rtdbBaseUrl/users/$username.json');
      final body = jsonEncode({
        'username': username,
        'password': password,
        'role': 'petugas', // ✅ sesuaikan DB
        'jabatan': jabatan,
        'status': 'Aktif',
        'aktif': true,
      });

      final resp = await http.put(uri, body: body).timeout(const Duration(seconds: 10));

      if (resp.statusCode == 200) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Petugas berhasil ditambahkan.')),
        );
        _usernamePetugasC.clear();
        _passwordPetugasC.clear();
        _konfirmasiPetugasC.clear();
        _jabatanPetugasC.text = 'petugas';
        await _fetchPetugasFromFirebase();
      } else {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal menambah petugas (kode: ${resp.statusCode}).')),
        );
      }
    } on TimeoutException {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Timeout saat menambah petugas.')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal menambah petugas: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isSavingPetugas = false);
    }
  }

  Future<void> _toggleStatusPetugas(_PetugasUser u) async {
    final bool aktif = u.status.toLowerCase() == 'aktif';
    final newStatus = aktif ? 'Nonaktif' : 'Aktif';

    try {
      final uri = Uri.parse('$rtdbBaseUrl/users/${u.key}.json');
      final body = jsonEncode({'status': newStatus, 'aktif': newStatus == 'Aktif'});

      final resp = await http.patch(uri, body: body).timeout(const Duration(seconds: 10));

      if (resp.statusCode == 200) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Status ${u.username} diubah menjadi $newStatus.')),
        );
        await _fetchPetugasFromFirebase();
      } else {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Gagal mengubah status petugas.')),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal mengubah status: $e')),
      );
    }
  }

  Future<void> _resetPasswordPetugas(_PetugasUser u) async {
    const defaultPassword = '12345678';

    try {
      final uri = Uri.parse('$rtdbBaseUrl/users/${u.key}.json');
      final body = jsonEncode({'password': defaultPassword});

      final resp = await http.patch(uri, body: body).timeout(const Duration(seconds: 10));

      if (resp.statusCode == 200) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Password ${u.username} berhasil di-reset ke "$defaultPassword".')),
        );
        await _fetchPetugasFromFirebase();
      } else {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Gagal reset password petugas.')),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal reset password: $e')),
      );
    }
  }

  Future<void> _hapusPetugas(_PetugasUser u) async {
    final ok = await _showModernConfirmDialog(
      icon: Icons.delete_forever_rounded,
      iconBg: const Color(0xFFFFEBEE),
      iconColor: const Color(0xFFC62828),
      title: 'Hapus Akun Petugas',
      message: 'Akun ${u.username} akan dihapus secara permanen dari sistem. Tindakan ini tidak dapat dibatalkan.',
      primaryLabel: 'Hapus',
      primaryColor: const Color(0xFFC62828),
    );

    if (ok != true) return;

    try {
      final uri = Uri.parse('$rtdbBaseUrl/users/${u.key}.json');
      final resp = await http.delete(uri).timeout(const Duration(seconds: 10));

      if (resp.statusCode == 200) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Akun ${u.username} berhasil dihapus.')),
        );
        await _fetchPetugasFromFirebase();
      } else {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Gagal menghapus akun petugas.')),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal menghapus akun: $e')),
      );
    }
  }

  // =========================
  // DIALOG MODERN
  // =========================
  Future<bool?> _showModernConfirmDialog({
    required IconData icon,
    required Color iconBg,
    required Color iconColor,
    required String title,
    required String message,
    required String primaryLabel,
    required Color primaryColor,
  }) {
    return showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        insetPadding: const EdgeInsets.symmetric(horizontal: 24),
        titlePadding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
        contentPadding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
        actionsPadding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        title: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CircleAvatar(
              radius: 22,
              backgroundColor: iconBg,
              child: Icon(icon, color: iconColor, size: 22),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF0E2A47),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    message,
                    style: const TextStyle(fontSize: 13, color: Colors.black54),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          OutlinedButton(
            onPressed: () => Navigator.pop(context, false),
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
            ),
            child: const Text('Batal', style: TextStyle(fontSize: 13)),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: primaryColor,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
              elevation: 1,
            ),
            child: Text(
              primaryLabel,
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmToggleStatus(_PetugasUser u) async {
    final bool aktif = u.status.toLowerCase() == 'aktif';
    final String actionLabel = aktif ? 'Nonaktifkan' : 'Aktifkan';

    final ok = await _showModernConfirmDialog(
      icon: aktif ? Icons.pause_circle_filled_rounded : Icons.play_circle_fill_rounded,
      iconBg: const Color(0xFFE3F2FD),
      iconColor: const Color(0xFF1565C0),
      title: '$actionLabel Petugas',
      message: 'Anda akan $actionLabel akun ${u.username}. Status dapat diubah kembali kapan saja.',
      primaryLabel: actionLabel,
      primaryColor: const Color(0xFF1565C0),
    );

    if (ok == true) {
      await _toggleStatusPetugas(u);
    }
  }

  Future<void> _confirmResetPassword(_PetugasUser u) async {
    const defaultPassword = '12345678';

    final ok = await _showModernConfirmDialog(
      icon: Icons.refresh_rounded,
      iconBg: const Color(0xFFFFF8E1),
      iconColor: const Color(0xFFEF6C00),
      title: 'Reset Password',
      message:
      'Password akun ${u.username} akan direset ke "$defaultPassword". '
          'Pastikan petugas segera mengganti password setelah login.',
      primaryLabel: 'Reset',
      primaryColor: const Color(0xFFEF6C00),
    );

    if (ok == true) {
      await _resetPasswordPetugas(u);
    }
  }

  // =========================
  // TOP BAR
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
            Image.asset('assets/logo.png', height: 30, fit: BoxFit.contain),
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
  // DRAWER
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
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: Row(
                  children: [
                    Image.asset('assets/logo.png', height: 32, fit: BoxFit.contain),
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

              // profil (klik -> Profil)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                child: InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: () {
                    setState(() => _selectedMenuIndex = 3);
                    Navigator.pop(context);
                  },
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.10),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: Colors.white.withOpacity(0.14)),
                    ),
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
                              // ✅ tampilkan jabatan, bukan role
                              Text(
                                _atasanJabatan,
                                style: const TextStyle(color: Colors.white70, fontSize: 13),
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
                icon: Icons.manage_accounts_rounded,
                label: 'Kelola Akun Petugas',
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
                          style: TextStyle(color: Colors.red, fontWeight: FontWeight.w600),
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
              Icon(icon, color: selected ? const Color(0xFF0E2A47) : Colors.white),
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
        return _buildKelolaAkunPetugasPage();
      case 3:
        return _buildProfilAtasanPage();
      default:
        return const SizedBox.shrink();
    }
  }

  // =========================
  // PROFIL ATASAN
  // =========================
  Widget _buildProfilAtasanPage() {
    final bool isDefaultPw = _atasanPasswordDb.isNotEmpty && _atasanPasswordDb == _defaultPassword;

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
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'Atasan dapat memperbarui password akun untuk keamanan.',
            style: TextStyle(color: Colors.black54, fontSize: 13),
          ),
          const SizedBox(height: 16),

          // CARD IDENTITAS
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF0E2A47), Color(0xFF1565C0)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(18),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.10),
                  blurRadius: 12,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 28,
                  backgroundColor: Colors.white,
                  child: Text(
                    widget.nama.isNotEmpty ? widget.nama[0].toUpperCase() : 'A',
                    style: const TextStyle(
                      color: Color(0xFF0E2A47),
                      fontWeight: FontWeight.w800,
                      fontSize: 20,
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
                          fontWeight: FontWeight.w800,
                          fontSize: 16,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '@${widget.username}',
                        style: const TextStyle(color: Colors.white70, fontSize: 12.5),
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          _chipLight(icon: Icons.badge_rounded, label: 'Jabatan: $_atasanJabatan'),
                          _chipLight(icon: Icons.verified_user_rounded, label: 'Status: $_atasanStatus'),
                        ],
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: _isLoadingProfile ? null : _fetchAtasanProfileFromFirebase,
                  icon: const Icon(Icons.refresh_rounded, color: Colors.white),
                  tooltip: 'Refresh',
                ),
              ],
            ),
          ),

          const SizedBox(height: 14),

          if (_isLoadingProfile)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: const Color(0xFFE0E3EC)),
              ),
              child: const Row(
                children: [
                  SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)),
                  SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Memuat data profil...',
                      style: TextStyle(fontSize: 13, color: Colors.black54),
                    ),
                  ),
                ],
              ),
            )
          else if (isDefaultPw)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFFFFF8E1),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0xFFFFECB3)),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: const [
                  Icon(Icons.warning_amber_rounded, color: Color(0xFFEF6C00)),
                  SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Password Anda masih default (12345678). Demi keamanan, segera ubah password agar akun tidak digunakan pihak lain.',
                      style: TextStyle(fontSize: 13, color: Colors.black87),
                    ),
                  ),
                ],
              ),
            ),

          const SizedBox(height: 16),

          // CARD UBAH PASSWORD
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
              border: Border.all(color: const Color(0xFFE0E3EC), width: 0.7),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Ubah Password',
                  style: TextStyle(
                    color: Color(0xFF0E2A47),
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Masukkan password saat ini, lalu buat password baru.',
                  style: TextStyle(color: Colors.black54, fontSize: 12.5),
                ),
                const SizedBox(height: 14),

                _passwordFieldAtasan(
                  label: 'Password Saat Ini',
                  controller: _currentPwAtasanC,
                  hint: 'Masukkan password saat ini',
                  obscure: _obscureCurrentAtasan,
                  onToggle: () => setState(() => _obscureCurrentAtasan = !_obscureCurrentAtasan),
                ),
                const SizedBox(height: 10),
                _passwordFieldAtasan(
                  label: 'Password Baru',
                  controller: _newPwAtasanC,
                  hint: 'Minimal 8 karakter',
                  obscure: _obscureNewAtasan,
                  onToggle: () => setState(() => _obscureNewAtasan = !_obscureNewAtasan),
                ),
                const SizedBox(height: 10),
                _passwordFieldAtasan(
                  label: 'Konfirmasi Password Baru',
                  controller: _confirmPwAtasanC,
                  hint: 'Ulangi password baru',
                  obscure: _obscureConfirmAtasan,
                  onToggle: () => setState(() => _obscureConfirmAtasan = !_obscureConfirmAtasan),
                ),

                const SizedBox(height: 14),

                Row(
                  children: [
                    OutlinedButton(
                      onPressed: _isSavingAtasanPassword
                          ? null
                          : () {
                        _currentPwAtasanC.clear();
                        _newPwAtasanC.clear();
                        _confirmPwAtasanC.clear();
                      },
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFF0E2A47),
                        side: const BorderSide(color: Color(0xFFE0E3EC)),
                        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
                        textStyle: const TextStyle(fontSize: 13),
                      ),
                      child: const Text('Reset Form'),
                    ),
                    const Spacer(),
                    ElevatedButton.icon(
                      onPressed: _isSavingAtasanPassword ? null : _ubahPasswordAtasan,
                      icon: _isSavingAtasanPassword
                          ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                        ),
                      )
                          : const Icon(Icons.lock_reset_rounded, size: 18),
                      label: const Text(
                        'Simpan Password',
                        style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF1565C0),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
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

  Widget _chipLight({required IconData icon, required String label}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.14),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: Colors.white.withOpacity(0.18)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: Colors.white, size: 16),
          const SizedBox(width: 6),
          Text(
            label,
            style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }

  Widget _passwordFieldAtasan({
    required String label,
    required TextEditingController controller,
    required String hint,
    required bool obscure,
    required VoidCallback onToggle,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(fontSize: 12, color: Colors.black54)),
        const SizedBox(height: 4),
        TextField(
          controller: controller,
          obscureText: obscure,
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: const TextStyle(fontSize: 13, color: Colors.black38),
            filled: true,
            fillColor: const Color(0xFFF7F8FC),
            contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(color: Color(0xFFE0E3EC)),
            ),
            suffixIcon: IconButton(
              icon: Icon(
                obscure ? Icons.visibility_off_rounded : Icons.visibility_rounded,
                size: 18,
                color: Colors.black45,
              ),
              onPressed: onToggle,
            ),
          ),
          style: const TextStyle(fontSize: 13),
        ),
      ],
    );
  }

  // =========================
  // DASHBOARD CONTENT (DINAMIS)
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
            'Dashboard Atasan',
            style: TextStyle(
              color: Color(0xFF0E2A47),
              fontSize: 22,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Selamat datang, ${widget.nama}',
            style: const TextStyle(color: Colors.black54, fontSize: 13),
          ),
          const SizedBox(height: 16),

          isWide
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
          ),

          const SizedBox(height: 20),

          Row(
            mainAxisAlignment: MainAxisAlignment.start,
            children: [
              const Text(
                'Tahun',
                style: TextStyle(
                  fontSize: 14,
                  color: Color(0xFF0E2A47),
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(30),
                  border: Border.all(color: const Color(0xFFE0E2EC)),
                ),
                child: DropdownButton<int>(
                  value: _selectedYear,
                  underline: const SizedBox(),
                  isDense: true,
                  onChanged: (v) async {
                    if (v == null) return;
                    setState(() => _selectedYear = v);
                    await _fetchDashboardYearData(_selectedYear);
                  },
                  items: _yearOptions
                      .map(
                        (y) => DropdownMenuItem(
                      value: y,
                      child: Text(
                        '$y',
                        style: const TextStyle(fontSize: 14, color: Color(0xFF0E2A47)),
                      ),
                    ),
                  )
                      .toList(),
                ),
              ),
              const SizedBox(width: 12),
              ElevatedButton(
                onPressed: () async {
                  await _fetchDashboardYearData(_selectedYear);
                  if (!mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Dashboard diperbarui untuk tahun $_selectedYear')),
                  );
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF1565C0),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 10),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
                ),
                child: _isLoadingDashboard
                    ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                  ),
                )
                    : const Text(
                  'Terapkan',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),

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

          const SizedBox(height: 20),
          _cardPieChart(),
        ],
      ),
    );
  }

  // =========================
  // STAT CARDS
  // =========================
  Widget _statCardTotalPenerima() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 10, offset: const Offset(0, 4)),
        ],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(color: const Color(0xFFE9F2FF), borderRadius: BorderRadius.circular(14)),
            child: const Icon(Icons.groups_rounded, color: Color(0xFF1565C0), size: 26),
          ),
          const SizedBox(width: 12),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Total Penerima ($_selectedYear)',
                style: const TextStyle(
                  color: Color(0xFF0E2A47),
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '$_dashTotalPenerima',
                style: const TextStyle(
                  color: Color(0xFF1565C0),
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const Spacer(),
          const Icon(Icons.person_outline_rounded, color: Color(0xFFB0B4C5)),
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
          BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 10, offset: const Offset(0, 4)),
        ],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(color: const Color(0xFFFFF0E0), borderRadius: BorderRadius.circular(14)),
            child: const Icon(Icons.card_giftcard_rounded, color: Color(0xFFEF6C00), size: 26),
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
                '$_dashJenisBantuanAktif',
                style: const TextStyle(
                  color: Color(0xFFEF6C00),
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const Spacer(),
          const Icon(Icons.menu_rounded, color: Color(0xFFB0B4C5)),
        ],
      ),
    );
  }

  // =========================
  // BAR CHART – Penerima per Kecamatan (DINAMIS)
  // =========================
  Widget _cardBarChart() {
    final barData = _dashKecamatanCounts;

    final maxY = barData.isEmpty
        ? 5.0
        : (barData.values.reduce((a, b) => a > b ? a : b) + 1);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 10, offset: const Offset(0, 4))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Penerima per Kecamatan — $_selectedYear',
            style: const TextStyle(color: Color(0xFF0E2A47), fontSize: 14, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 4),
          const Text('Jumlah penerima di setiap kecamatan.', style: TextStyle(color: Colors.black45, fontSize: 11)),
          const SizedBox(height: 16),
          if (_isLoadingDashboard)
            const SizedBox(height: 220, child: Center(child: CircularProgressIndicator()))
          else if (barData.isEmpty)
            const SizedBox(
              height: 220,
              child: Center(child: Text('Belum ada data untuk tahun ini.', style: TextStyle(color: Colors.black54))),
            )
          else
            SizedBox(
              height: 220,
              child: BarChart(
                BarChartData(
                  maxY: maxY,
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
                        getTitlesWidget: (value, meta) => Text(value.toInt().toString(), style: const TextStyle(fontSize: 10)),
                      ),
                    ),
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        getTitlesWidget: (value, meta) {
                          final index = value.toInt();
                          if (index < 0 || index >= barData.length) return const SizedBox.shrink();
                          final text = barData.keys.elementAt(index);
                          return Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: Text(text, style: const TextStyle(fontSize: 10)),
                          );
                        },
                      ),
                    ),
                    topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                    rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  // =========================
  // LINE CHART – Tren Bulanan (DINAMIS)
  // =========================
  Widget _cardLineChart() {
    final monthly = _dashMonthlyCounts;
    final maxVal = monthly.isEmpty ? 0.0 : monthly.reduce((a, b) => a > b ? a : b);
    final maxY = math.max(5.0, maxVal + 1);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 10, offset: const Offset(0, 4))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Tren Bulanan ($_selectedYear)',
            style: const TextStyle(color: Color(0xFF0E2A47), fontSize: 14, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 4),
          const Text('Pergerakan jumlah penerima per bulan.', style: TextStyle(color: Colors.black45, fontSize: 11)),
          const SizedBox(height: 16),
          if (_isLoadingDashboard)
            const SizedBox(height: 220, child: Center(child: CircularProgressIndicator()))
          else
            SizedBox(
              height: 220,
              child: LineChart(
                LineChartData(
                  minY: 0,
                  maxY: maxY,
                  gridData: FlGridData(show: true),
                  borderData: FlBorderData(show: false),
                  titlesData: FlTitlesData(
                    leftTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 28,
                        interval: 1,
                        getTitlesWidget: (value, meta) => Text(value.toInt().toString(), style: const TextStyle(fontSize: 10)),
                      ),
                    ),
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        interval: 1,
                        getTitlesWidget: (value, meta) {
                          const labels = ['Jan','Feb','Mar','Apr','Mei','Jun','Jul','Agu','Sep','Okt','Nov','Des'];
                          final idx = value.toInt();
                          if (idx < 0 || idx >= labels.length) return const SizedBox.shrink();
                          return Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: Text(labels[idx], style: const TextStyle(fontSize: 10)),
                          );
                        },
                      ),
                    ),
                    topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                    rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  ),
                  lineBarsData: [
                    LineChartBarData(
                      isCurved: true,
                      barWidth: 3,
                      isStrokeCapRound: true,
                      spots: [
                        for (int i = 0; i < monthly.length; i++) FlSpot(i.toDouble(), monthly[i]),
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
  // PIE CHART – Distribusi Jenis Bantuan (DINAMIS)
  // =========================
  Widget _cardPieChart() {
    final entries = _dashJenisCounts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    final palette = <Color>[
      const Color(0xFF42A5F5),
      const Color(0xFFFFA726),
      const Color(0xFF66BB6A),
      const Color(0xFFAB47BC),
      const Color(0xFF26A69A),
      const Color(0xFFEF5350),
      const Color(0xFF8D6E63),
      const Color(0xFF5C6BC0),
    ];

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 10, offset: const Offset(0, 4))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Distribusi Jenis Bantuan — $_selectedYear',
            style: const TextStyle(color: Color(0xFF0E2A47), fontSize: 14, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 4),
          const Text('Perbandingan jumlah penerima berdasarkan jenis bantuan.', style: TextStyle(color: Colors.black45, fontSize: 11)),
          const SizedBox(height: 16),

          if (_isLoadingDashboard)
            const SizedBox(height: 220, child: Center(child: CircularProgressIndicator()))
          else if (entries.isEmpty)
            const SizedBox(
              height: 220,
              child: Center(child: Text('Belum ada data untuk tahun ini.', style: TextStyle(color: Colors.black54))),
            )
          else ...[
              Wrap(
                spacing: 12,
                runSpacing: 4,
                children: [
                  for (int i = 0; i < entries.length; i++)
                    _legendDot('${entries[i].key} (${entries[i].value})', palette[i % palette.length]),
                ],
              ),
              const SizedBox(height: 12),
              SizedBox(
                height: 220,
                child: PieChart(
                  PieChartData(
                    sectionsSpace: 2,
                    centerSpaceRadius: 40,
                    sections: [
                      for (int i = 0; i < entries.length; i++)
                        PieChartSectionData(
                          value: entries[i].value.toDouble(),
                          title: '',
                          radius: 70,
                          color: palette[i % palette.length],
                        ),
                    ],
                  ),
                ),
              ),
            ],
        ],
      ),
    );
  }

  Widget _legendDot(String label, Color color) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(width: 10, height: 10, decoration: BoxDecoration(shape: BoxShape.circle, color: color)),
        const SizedBox(width: 4),
        Text(label, style: const TextStyle(fontSize: 11, color: Colors.black54)),
      ],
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
            style: TextStyle(color: Color(0xFF0E2A47), fontSize: 22, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          const Text(
            'Atasan dapat meninjau daftar penerima bantuan yang telah diverifikasi.',
            style: TextStyle(color: Colors.black54, fontSize: 13),
          ),
          const SizedBox(height: 16),

          // FILTER CARD
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
              boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 10, offset: const Offset(0, 4))],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(child: _dropdownFilterYear()),
                    const SizedBox(width: 12),
                    Expanded(child: _dropdownFilterMonth()),
                  ],
                ),
                const SizedBox(height: 12),
                _nikFilterField(),
                const SizedBox(height: 12),
                Row(
                  children: [
                    ElevatedButton(
                      onPressed: _applyFilters,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF1565C0),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
                      ),
                      child: const Text('Terapkan', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                    ),
                    const SizedBox(width: 8),
                    OutlinedButton(
                      onPressed: _resetFilters,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFF0E2A47),
                        side: const BorderSide(color: Color(0xFFE0E3EC)),
                        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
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

          Align(
            alignment: Alignment.centerRight,
            child: ElevatedButton.icon(
              onPressed: _exportPdf,
              icon: const Icon(Icons.picture_as_pdf_outlined, size: 18),
              label: const Text(
                'Cetak PDF',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFD32F2F),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
                elevation: 2,
              ),
            ),
          ),

          const SizedBox(height: 10),

          _isLoadingPenerima
              ? const Center(child: Padding(padding: EdgeInsets.only(top: 40), child: CircularProgressIndicator()))
              : _filteredPenerima.isEmpty
              ? const Padding(
            padding: EdgeInsets.only(top: 32),
            child: Center(
              child: Text(
                'Belum ada data penerima sesuai filter.',
                style: TextStyle(color: Colors.black54, fontSize: 13),
              ),
            ),
          )
              : _buildPenerimaTable(),
        ],
      ),
    );
  }

  Widget _dropdownFilterYear() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Tahun', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Color(0xFF0E2A47))),
        const SizedBox(height: 6),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: const Color(0xFFF7F8FC),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: const Color(0xFFE0E3EC)),
          ),
          child: DropdownButton<String>(
            value: _filterYear,
            isExpanded: true,
            underline: const SizedBox(),
            icon: const Icon(Icons.keyboard_arrow_down_rounded, size: 20),
            style: const TextStyle(fontSize: 13, color: Color(0xFF0E2A47)),
            onChanged: (v) => setState(() => _filterYear = v ?? 'Semua'),
            items: _filterYearOptions.map((y) => DropdownMenuItem(value: y, child: Text(y))).toList(),
          ),
        ),
      ],
    );
  }

  Widget _dropdownFilterMonth() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Bulan', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Color(0xFF0E2A47))),
        const SizedBox(height: 6),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: const Color(0xFFF7F8FC),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: const Color(0xFFE0E3EC)),
          ),
          child: DropdownButton<String>(
            value: _filterMonth,
            isExpanded: true,
            underline: const SizedBox(),
            icon: const Icon(Icons.keyboard_arrow_down_rounded, size: 20),
            style: const TextStyle(fontSize: 13, color: Color(0xFF0E2A47)),
            onChanged: (v) => setState(() => _filterMonth = v ?? 'Semua'),
            items: _filterMonthOptions.map((m) => DropdownMenuItem(value: m, child: Text(m))).toList(),
          ),
        ),
      ],
    );
  }

  Widget _nikFilterField() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('NIK', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Color(0xFF0E2A47))),
        const SizedBox(height: 6),
        TextField(
          controller: _nikSearchC,
          decoration: InputDecoration(
            hintText: 'Cari NIK...',
            hintStyle: const TextStyle(fontSize: 13, color: Colors.black45),
            filled: true,
            fillColor: const Color(0xFFF7F8FC),
            contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(color: Color(0xFFE0E3EC)),
            ),
            prefixIcon: const Icon(Icons.search_rounded, size: 18, color: Colors.black38),
          ),
          style: const TextStyle(fontSize: 13),
        ),
      ],
    );
  }

  Widget _buildPenerimaTable() {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 8, offset: const Offset(0, 3))],
        border: Border.all(color: const Color(0xFFE0E3EC), width: 0.7),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: DataTable(
            headingRowColor: MaterialStateProperty.all(const Color(0xFFF5F7FB)),
            dividerThickness: 0.5,
            columnSpacing: 28,
            headingRowHeight: 42,
            dataRowMinHeight: 40,
            dataRowMaxHeight: 56,
            columns: const [
              DataColumn(label: Padding(padding: EdgeInsets.symmetric(horizontal: 4), child: Text('NIK', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Color(0xFF0E2A47))))),
              DataColumn(label: Padding(padding: EdgeInsets.symmetric(horizontal: 4), child: Text('Nama', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Color(0xFF0E2A47))))),
              DataColumn(label: Padding(padding: EdgeInsets.symmetric(horizontal: 4), child: Text('Kecamatan', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Color(0xFF0E2A47))))),
              DataColumn(label: Padding(padding: EdgeInsets.symmetric(horizontal: 4), child: Text('Tanggal', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Color(0xFF0E2A47))))),
              DataColumn(label: Padding(padding: EdgeInsets.symmetric(horizontal: 4), child: Text('Aksi', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Color(0xFF0E2A47))))),
            ],
            rows: _filteredPenerima.asMap().entries.map((entry) {
              final idx = entry.key;
              final p = entry.value;
              final tanggalStr = p.tanggal == null ? '-' : _dateFormat.format(p.tanggal!);
              final bool isEven = idx % 2 == 0;

              return DataRow(
                color: MaterialStateProperty.resolveWith((states) => isEven ? Colors.white : const Color(0xFFFDFDFE)),
                cells: [
                  DataCell(Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: Text(p.nik, style: const TextStyle(fontSize: 11, color: Color(0xFF1565C0), fontWeight: FontWeight.w600)),
                  )),
                  DataCell(Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: Text(p.nama, style: const TextStyle(fontSize: 11)),
                  )),
                  DataCell(Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: Text(p.kecamatan, style: const TextStyle(fontSize: 11)),
                  )),
                  DataCell(Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: Text(tanggalStr, style: const TextStyle(fontSize: 11)),
                  )),
                  DataCell(Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: TextButton(
                      onPressed: () {
                        Navigator.of(context).push(MaterialPageRoute(builder: (_) => DetailPenerimaPage(penerima: p)));
                      },
                      style: TextButton.styleFrom(
                        backgroundColor: const Color(0xFF1565C0),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                      ),
                      child: const Text('Detail', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600)),
                    ),
                  )),
                ],
              );
            }).toList(),
          ),
        ),
      ),
    );
  }

  // =========================
  // KELOLA AKUN PETUGAS PAGE
  // =========================
  Widget _buildKelolaAkunPetugasPage() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Kelola Akun Petugas',
            style: TextStyle(color: Color(0xFF0E2A47), fontSize: 22, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          const Text('Sumber data Firebase: users', style: TextStyle(color: Colors.black45, fontSize: 12)),
          const SizedBox(height: 16),

          // CARD TAMBAH PETUGAS
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
              boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 10, offset: const Offset(0, 4))],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Tambah Petugas', style: TextStyle(color: Color(0xFF0E2A47), fontSize: 14, fontWeight: FontWeight.w600)),
                const SizedBox(height: 12),

                _fieldText(label: 'Username', controller: _usernamePetugasC, hint: 'Masukkan username petugas'),
                const SizedBox(height: 10),

                _passwordField(label: 'Password', controller: _passwordPetugasC, hint: 'Buat password'),
                const SizedBox(height: 10),

                _passwordField(label: 'Konfirmasi Password', controller: _konfirmasiPetugasC, hint: 'Ulangi password'),
                const SizedBox(height: 10),

                _fieldText(label: 'Jabatan', controller: _jabatanPetugasC, hint: 'petugas'),
                const SizedBox(height: 14),

                Align(
                  alignment: Alignment.centerRight,
                  child: ElevatedButton(
                    onPressed: _isSavingPetugas ? null : _tambahPetugas,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF1565C0),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 10),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
                    ),
                    child: _isSavingPetugas
                        ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                      ),
                    )
                        : const Text('Simpan', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 18),

          _isLoadingPetugas
              ? const Center(child: Padding(padding: EdgeInsets.only(top: 32), child: CircularProgressIndicator()))
              : _listPetugas.isEmpty
              ? const Padding(
            padding: EdgeInsets.only(top: 16),
            child: Center(child: Text('Belum ada data petugas.', style: TextStyle(color: Colors.black54, fontSize: 13))),
          )
              : Container(
            width: double.infinity,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
              boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 8, offset: const Offset(0, 3))],
              border: Border.all(color: const Color(0xFFE0E3EC), width: 0.7),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: DataTable(
                  columnSpacing: 24,
                  headingRowColor: MaterialStateProperty.all(const Color(0xFFF5F7FB)),
                  headingRowHeight: 42,
                  dataRowMinHeight: 40,
                  dataRowMaxHeight: 56,
                  columns: const [
                    DataColumn(label: Text('Username', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Color(0xFF0E2A47)))),
                    DataColumn(label: Text('Jabatan', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Color(0xFF0E2A47)))),
                    DataColumn(label: Text('Status', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Color(0xFF0E2A47)))),
                    DataColumn(label: Text('Aksi', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Color(0xFF0E2A47)))),
                  ],
                  rows: _listPetugas.asMap().entries.map((entry) {
                    final idx = entry.key;
                    final u = entry.value;
                    final bool isEven = idx % 2 == 0;
                    final bool isAktif = u.status.toLowerCase() == 'aktif';

                    return DataRow(
                      color: MaterialStateProperty.resolveWith((states) => isEven ? Colors.white : const Color(0xFFFDFDFE)),
                      cells: [
                        DataCell(Text(u.username, style: const TextStyle(fontSize: 11))),
                        DataCell(Text(u.jabatan, style: const TextStyle(fontSize: 11))),
                        DataCell(_statusBadgeSmall(isAktif)),
                        DataCell(
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              _actionPillButton(
                                label: isAktif ? 'Nonaktifkan' : 'Aktifkan',
                                bgColor: const Color(0xFFE3F2FD),
                                fgColor: const Color(0xFF1565C0),
                                onTap: () => _confirmToggleStatus(u),
                              ),
                              const SizedBox(width: 6),
                              _actionPillButton(
                                label: 'Reset',
                                bgColor: const Color(0xFFFFF8E1),
                                fgColor: const Color(0xFFEF6C00),
                                onTap: () => _confirmResetPassword(u),
                              ),
                              const SizedBox(width: 6),
                              _actionPillButton(
                                label: 'Hapus',
                                bgColor: const Color(0xFFFFEBEE),
                                fgColor: const Color(0xFFC62828),
                                onTap: () => _hapusPetugas(u),
                              ),
                            ],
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
  // HELPER FIELD & BADGE
  // =========================
  Widget _fieldText({
    required String label,
    required TextEditingController controller,
    String? hint,
    bool obscure = false,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(fontSize: 12, color: Colors.black54)),
        const SizedBox(height: 4),
        TextField(
          controller: controller,
          obscureText: obscure,
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: const TextStyle(fontSize: 13, color: Colors.black38),
            filled: true,
            fillColor: const Color(0xFFF7F8FC),
            contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(color: Color(0xFFE0E3EC)),
            ),
          ),
          style: const TextStyle(fontSize: 13),
        ),
      ],
    );
  }

  Widget _passwordField({
    required String label,
    required TextEditingController controller,
    required String hint,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(fontSize: 12, color: Colors.black54)),
        const SizedBox(height: 4),
        TextField(
          controller: controller,
          obscureText: _obscurePassword,
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: const TextStyle(fontSize: 13, color: Colors.black38),
            filled: true,
            fillColor: const Color(0xFFF7F8FC),
            contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(color: Color(0xFFE0E3EC)),
            ),
            suffixIcon: IconButton(
              icon: Icon(
                _obscurePassword ? Icons.visibility_off_rounded : Icons.visibility_rounded,
                size: 18,
                color: Colors.black45,
              ),
              onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
            ),
          ),
          style: const TextStyle(fontSize: 13),
        ),
      ],
    );
  }

  Widget _statusBadgeSmall(bool isAktif) {
    final Color bg = isAktif ? const Color(0xFFE8F5E9) : const Color(0xFFFFEBEE);
    final Color fg = isAktif ? const Color(0xFF2E7D32) : const Color(0xFFC62828);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(20)),
      child: Text(
        isAktif ? 'Aktif' : 'Nonaktif',
        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: fg),
      ),
    );
  }

  Widget _actionPillButton({
    required String label,
    required Color bgColor,
    required Color fgColor,
    required VoidCallback onTap,
  }) {
    return TextButton(
      onPressed: onTap,
      style: TextButton.styleFrom(
        backgroundColor: bgColor,
        foregroundColor: fgColor,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        minimumSize: Size.zero,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      ),
      child: Text(label, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w500)),
    );
  }
}

// =========================
// MODEL DATA PENERIMA
// =========================
class _PenerimaItem {
  final String nik;
  final String nama;
  final String kecamatan;
  final String kelurahan;
  final String alamat;
  final DateTime? tanggal;
  final int? bulan;
  final int? tahun;
  final List<_BantuanInfo> bantuan;

  _PenerimaItem({
    required this.nik,
    required this.nama,
    required this.kecamatan,
    required this.kelurahan,
    required this.alamat,
    required this.tanggal,
    required this.bulan,
    required this.tahun,
    required this.bantuan,
  });
}

class _BantuanInfo {
  final String nama;
  final bool statusYa;
  final String periode;

  _BantuanInfo({
    required this.nama,
    required this.statusYa,
    required this.periode,
  });
}

// =========================
// MODEL DATA PETUGAS
// =========================
class _PetugasUser {
  final String key;
  final String username;
  final String jabatan;
  final String status;
  final String password;

  _PetugasUser({
    required this.key,
    required this.username,
    required this.jabatan,
    required this.status,
    required this.password,
  });
}

// =========================
// DETAIL PENERIMA PAGE
// =========================
class DetailPenerimaPage extends StatelessWidget {
  final _PenerimaItem penerima;

  const DetailPenerimaPage({super.key, required this.penerima});

  @override
  Widget build(BuildContext context) {
    final DateFormat fmt = DateFormat('dd/MM/yyyy');
    final tanggalStr = penerima.tanggal == null ? '-' : fmt.format(penerima.tanggal!);

    final List<_BantuanInfo> left = [];
    final List<_BantuanInfo> right = [];
    for (int i = 0; i < penerima.bantuan.length; i++) {
      if (i.isEven) {
        left.add(penerima.bantuan[i]);
      } else {
        right.add(penerima.bantuan[i]);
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
          style: TextStyle(color: Color(0xFF0E2A47), fontSize: 16, fontWeight: FontWeight.w600),
        ),
        centerTitle: true,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // CARD DATA UTAMA
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(18),
                  boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 10, offset: const Offset(0, 4))],
                ),
                child: Column(
                  children: [
                    _detailField(label: 'NIK', value: penerima.nik),
                    const SizedBox(height: 10),
                    _detailField(label: 'Nama', value: penerima.nama),
                    const SizedBox(height: 10),
                    _detailField(label: 'Kecamatan', value: penerima.kecamatan),
                    const SizedBox(height: 10),
                    _detailField(label: 'Kelurahan', value: penerima.kelurahan.isEmpty ? '-' : penerima.kelurahan),
                    const SizedBox(height: 10),
                    _detailField(label: 'Alamat', value: penerima.alamat),
                    const SizedBox(height: 10),
                    _detailField(label: 'Tanggal', value: tanggalStr),
                  ],
                ),
              ),

              const SizedBox(height: 20),

              // CARD JENIS BANTUAN
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(18),
                  boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 10, offset: const Offset(0, 4))],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Daftar Jenis Bantuan :',
                      style: TextStyle(color: Color(0xFF0E2A47), fontSize: 14, fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: left.map((b) => _bantuanEntry(b)).toList())),
                        const SizedBox(width: 16),
                        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: right.map((b) => _bantuanEntry(b)).toList())),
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

  Widget _detailField({required String label, required String value}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(fontSize: 12, color: Colors.black54)),
        const SizedBox(height: 4),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: const Color(0xFFF7F8FC),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: const Color(0xFFE0E3EC)),
          ),
          child: Text(value, style: const TextStyle(fontSize: 13, color: Color(0xFF0E2A47))),
        ),
      ],
    );
  }

  Widget _bantuanEntry(_BantuanInfo b) {
    final Color statusColor = b.statusYa ? const Color(0xFF2E7D32) : const Color(0xFFC62828);
    final String statusText = b.statusYa ? 'Ya' : 'Tidak';

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(b.nama, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: Color(0xFF0E2A47))),
          const SizedBox(height: 4),
          Row(
            children: [
              const Text('Status : ', style: TextStyle(fontSize: 12)),
              Text(statusText, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: statusColor)),
            ],
          ),
          const SizedBox(height: 2),
          Row(
            children: [
              const Text('Periode : ', style: TextStyle(fontSize: 12)),
              Text(b.periode, style: const TextStyle(fontSize: 12, color: Colors.black87)),
            ],
          ),
        ],
      ),
    );
  }
}

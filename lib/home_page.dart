import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:firebase_database/firebase_database.dart';

class HomePage extends StatelessWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) {
    final topInset = MediaQuery.of(context).padding.top;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.white,
        statusBarIconBrightness: Brightness.dark,
        statusBarBrightness: Brightness.light,
      ),
      child: Scaffold(
        backgroundColor: Colors.black,
        resizeToAvoidBottomInset: false,
        body: Stack(
          children: [
            // ================== BACKGROUND FULL SCREEN ==================
            Positioned.fill(
              child: Image.asset(
                'assets/img.png',
                fit: BoxFit.cover,
                alignment: const Alignment(0, 0.0),
              ),
            ),

            // Overlay gradasi biru di atas gambar
            Positioned.fill(
              child: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      const Color(0xFF1E3A8A).withOpacity(0.90),
                      const Color(0xFF1E3A8A).withOpacity(0.65),
                      const Color(0xFF1E3A8A).withOpacity(0.30),
                    ],
                    stops: const [0.0, 0.5, 1.0],
                  ),
                ),
              ),
            ),

            // ================== FOREGROUND CONTENT ==================
            SafeArea(
              top: false,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // ---------- HEADER PUTIH (MENUTUP STATUS BAR) ----------
                  Container(
                    padding: EdgeInsets.fromLTRB(16, topInset + 10, 16, 10),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.08),
                          blurRadius: 12,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(18),
                          child: Image.asset(
                            'assets/logo.png',
                            width: 36,
                            height: 36,
                            fit: BoxFit.cover,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'DINAS SOSIAL PARE–PARE',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Color(0xFF1E3A8A),
                              fontWeight: FontWeight.w800,
                              fontSize: 16,
                              letterSpacing: .2,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        TextButton(
                          onPressed: () => Navigator.pushNamed(context, '/login'),
                          style: TextButton.styleFrom(
                            foregroundColor: Colors.white,
                            backgroundColor: const Color(0xFF10B981),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 10,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(24),
                            ),
                          ),
                          child: const Text('Masuk'),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 16),

                  // ---------- HERO ----------
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                      child: Center(
                        child: SingleChildScrollView(
                          physics: const BouncingScrollPhysics(),
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 640),
                            child: Container(
                              padding: const EdgeInsets.fromLTRB(24, 28, 24, 28),
                              decoration: BoxDecoration(
                                color: Colors.black.withOpacity(0.18),
                                borderRadius: BorderRadius.circular(24),
                                border: Border.all(
                                  color: Colors.white.withOpacity(0.08),
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withOpacity(0.20),
                                    blurRadius: 24,
                                    offset: const Offset(0, 14),
                                  ),
                                ],
                              ),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const _ShadowText(
                                    'Selamat Datang di',
                                    color: Colors.white,
                                    fontSize: 26,
                                    fontWeight: FontWeight.w900,
                                  ),
                                  const SizedBox(height: 6),
                                  const _ShadowText(
                                    'PortalBansos kota Parepare',
                                    color: Color(0xFF7AF0C3),
                                    fontSize: 26,
                                    fontWeight: FontWeight.w900,
                                  ),
                                  const SizedBox(height: 12),
                                  _ShadowText(
                                    'Cek status penerima bantuan sosial menggunakan NIK Anda.',
                                    color: Colors.white.withOpacity(0.95),
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w500,
                                    maxLines: 3,
                                    textAlign: TextAlign.center,
                                  ),
                                  const SizedBox(height: 24),

                                  const _NikSearchBar(),

                                  const SizedBox(height: 10),
                                  Text(
                                    'Masukkan 16 digit NIK untuk mengecek status penerima bantuan.',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      color: Colors.white.withOpacity(0.90),
                                      fontSize: 12,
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

                  // ---------- FOOTER ----------
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.info_outline,
                          size: 14,
                          color: Colors.white.withOpacity(0.8),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          'Layanan resmi Dinas Sosial Kota Parepare',
                          style: TextStyle(
                            color: Colors.white.withOpacity(0.85),
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------- WIDGET: TEKS DENGAN BAYANGAN ----------------
class _ShadowText extends StatelessWidget {
  final String text;
  final Color color;
  final double fontSize;
  final FontWeight fontWeight;
  final int? maxLines;
  final TextAlign? textAlign;

  const _ShadowText(
      this.text, {
        required this.color,
        required this.fontSize,
        required this.fontWeight,
        this.maxLines,
        this.textAlign,
        super.key,
      });

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      maxLines: maxLines,
      textAlign: textAlign ?? TextAlign.center,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        color: color,
        fontSize: fontSize,
        fontWeight: fontWeight,
        height: 1.15,
        shadows: const [
          Shadow(blurRadius: 10, color: Colors.black26),
        ],
      ),
    );
  }
}

// ---------------- SEARCH BAR NIK + HASIL (RTDB) ----------------
class _NikSearchBar extends StatefulWidget {
  const _NikSearchBar({super.key});

  @override
  State<_NikSearchBar> createState() => _NikSearchBarState();
}

class _NikSearchBarState extends State<_NikSearchBar> {
  final _c = TextEditingController();

  bool _loading = false;
  String? _error;
  _Beneficiary? _result;

  static const List<String> _lookupPaths = [
    'penerima',
    'penduduk',
    'warga',
    'masyarakat',
    'data_penerima',
    'penerima_bansos',
    'dtks',
  ];

  static const List<_ProgramDef> _programDefs = [
    _ProgramDef('Rastra', keys: ['rastra', 'raskin']),
    _ProgramDef('PBI', keys: ['pbi', 'bpjs', 'jkn']),
    _ProgramDef('PKH', keys: ['pkh']),
    _ProgramDef('Atensi', keys: ['atensi']),
    _ProgramDef('Sembako', keys: ['sembako', 'bpnt']),
    _ProgramDef('Yapi', keys: ['yapi']),
  ];

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 560),
      child: Column(
        children: [
          SizedBox(
            height: 56,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Container(
                  height: 56,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(40),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.18),
                        blurRadius: 20,
                        offset: const Offset(0, 10),
                      ),
                    ],
                  ),
                  padding: const EdgeInsets.only(left: 16, right: 72),
                  child: Row(
                    children: [
                      const Icon(Icons.badge_outlined, color: Colors.grey),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          controller: _c,
                          keyboardType: TextInputType.number,
                          textInputAction: TextInputAction.search,
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                            LengthLimitingTextInputFormatter(16),
                          ],
                          decoration: const InputDecoration(
                            hintText: 'Cek NIK Penerima Bansos',
                            border: InputBorder.none,
                          ),
                          onSubmitted: (_) => _doSearch(),
                        ),
                      ),
                    ],
                  ),
                ),
                Positioned(
                  right: 4,
                  top: 4,
                  bottom: 4,
                  child: Material(
                    color: const Color(0xFF10B981),
                    shape: const CircleBorder(),
                    elevation: 4,
                    child: InkWell(
                      customBorder: const CircleBorder(),
                      onTap: _loading ? null : _doSearch,
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: _loading
                            ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.4,
                            color: Colors.white,
                          ),
                        )
                            : const Icon(Icons.search, color: Colors.white),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          if (_error != null) _InlineMessage.error(_error!),
          if (_result != null) _ResultCard(data: _result!),
        ],
      ),
    );
  }

  Future<void> _doSearch() async {
    final nik = _c.text.trim();

    setState(() {
      _error = null;
      _result = null;
    });

    if (nik.isEmpty) {
      setState(() => _error = 'Masukkan NIK pada kolom pencarian.');
      return;
    }
    if (nik.length != 16) {
      setState(() => _error = 'NIK harus 16 digit.');
      return;
    }

    setState(() => _loading = true);

    try {
      final found = await _fetchByNik(nik);
      if (!mounted) return;

      setState(() {
        _result = found;
        _error = found == null ? 'NIK tidak terdaftar di database.' : null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = 'Gagal mengambil data: $e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<_Beneficiary?> _fetchByNik(String nik) async {
    final root = FirebaseDatabase.instance.ref();

    for (final path in _lookupPaths) {
      final snap = await root.child(path).child(nik).get();
      if (snap.exists && snap.value != null) {
        final map = _toMap(snap.value);
        if (map.isNotEmpty) {
          final base = _parseBeneficiary(nik, map);
          final patched = _applyJenisBantuanFromCurrentRecord(base, map);
          final enriched = await _applyJenisBantuanFromRiwayat(nik, patched);
          return enriched;
        }
      }
    }

    for (final path in _lookupPaths) {
      final q = root.child(path).orderByChild('nik').equalTo(nik);
      final snap = await q.get();
      if (snap.exists && snap.value != null) {
        final map = _toMap(snap.value);
        if (map.isNotEmpty) {
          final firstKey = map.keys.first;
          final firstVal = _toMap(map[firstKey]);
          if (firstVal.isNotEmpty) {
            final base = _parseBeneficiary(nik, firstVal);
            final patched = _applyJenisBantuanFromCurrentRecord(base, firstVal);
            final enriched = await _applyJenisBantuanFromRiwayat(nik, patched);
            return enriched;
          }
        }
      }
    }

    return null;
  }

  _Beneficiary _parseBeneficiary(String nik, Map<String, dynamic> data) {
    final nama = _pickString(data, ['nama', 'name', 'nama_lengkap', 'fullname']) ?? '-';
    final kelurahan = _pickString(data, ['kelurahan', 'desa', 'village']) ?? '';
    final kecamatan = _pickString(data, ['kecamatan', 'kec', 'district']) ?? '';
    final alamat = _pickString(data, ['alamat', 'alamat_lengkap', 'address']) ?? '';
    final areaLine = [kelurahan, kecamatan].where((e) => e.trim().isNotEmpty).join(' • ');

    final bansos = _firstMapByKeys(data, [
      'bansos',
      'program',
      'bantuan',
      'bantuan_sosial',
      'status_bansos',
      'bansos_status',
      'data_bansos',
    ]) ??
        <String, dynamic>{};

    final flatAll = _flattenAny({'root': data, 'bansos': bansos});
    final programs = <String, _ProgramStatus>{};

    for (final def in _programDefs) {
      final extracted = _extractProgram(def, data, bansos, flatAll);
      final finalStatus = extracted.status ?? (extracted.periode != null ? true : false);

      programs[def.label] = _ProgramStatus(
        label: def.label,
        status: finalStatus,
        periode: extracted.periode,
      );
    }

    return _Beneficiary(
      nik: nik,
      nama: nama,
      areaLine: areaLine,
      alamat: alamat,
      programs: programs,
    );
  }

  _Beneficiary _applyJenisBantuanFromCurrentRecord(_Beneficiary base, Map<String, dynamic> record) {
    final bantuanList = _readStringList(record['jenis_bantuan']);
    if (bantuanList.isEmpty) return base;

    final bulan = _toInt(record['bulan']);
    final tahun = _toInt(record['tahun']);
    final period = _formatPeriod(bulan: bulan, tahun: tahun) ?? _parsePeriod(record['tanggal']);

    final normalized = bantuanList.map(_norm).toSet();

    final patched = <String, _ProgramStatus>{};
    for (final def in _programDefs) {
      final hit = def.tokensNorm.any((t) => normalized.contains(t));
      final old = base.programs[def.label] ?? _ProgramStatus(label: def.label, status: null, periode: null);

      if (hit) {
        patched[def.label] = _ProgramStatus(
          label: def.label,
          status: true,
          periode: old.periode ?? period,
        );
      } else {
        patched[def.label] = old;
      }
    }

    return _Beneficiary(
      nik: base.nik,
      nama: base.nama,
      areaLine: base.areaLine,
      alamat: base.alamat,
      programs: patched,
    );
  }

  Future<_Beneficiary> _applyJenisBantuanFromRiwayat(String nik, _Beneficiary base) async {
    try {
      final root = FirebaseDatabase.instance.ref();
      final snap = await root.child('riwayat_penerima').child(nik).get();
      if (!snap.exists || snap.value == null) return base;

      final records = _collectRiwayatRecords(snap.value);
      if (records.isEmpty) return base;

      final best = <String, _BestPeriod>{};

      for (final r in records) {
        final bantuan = _readStringList(r['jenis_bantuan']);
        if (bantuan.isEmpty) continue;

        final bulan = _toInt(r['bulan']);
        final tahun = _toInt(r['tahun']);
        final periode = _formatPeriod(bulan: bulan, tahun: tahun) ?? _parsePeriod(r['tanggal']);
        if (periode == null) continue;

        final score = (tahun ?? 0) * 100 + (bulan ?? 0);
        final setNorm = bantuan.map(_norm).toSet();

        for (final def in _programDefs) {
          final hit = def.tokensNorm.any((t) => setNorm.contains(t));
          if (!hit) continue;

          final cur = best[def.label];
          if (cur == null || score >= cur.score) {
            best[def.label] = _BestPeriod(score: score, periode: periode);
          }
        }
      }

      if (best.isEmpty) return base;

      final patched = <String, _ProgramStatus>{};
      for (final def in _programDefs) {
        final old = base.programs[def.label] ?? _ProgramStatus(label: def.label, status: null, periode: null);
        final b = best[def.label];
        if (b == null) {
          patched[def.label] = old;
          continue;
        }
        patched[def.label] = _ProgramStatus(label: def.label, status: true, periode: b.periode);
      }

      return _Beneficiary(
        nik: base.nik,
        nama: base.nama,
        areaLine: base.areaLine,
        alamat: base.alamat,
        programs: patched,
      );
    } catch (_) {
      return base;
    }
  }

  List<Map<String, dynamic>> _collectRiwayatRecords(dynamic node) {
    final out = <Map<String, dynamic>>[];

    void walk(dynamic cur) {
      if (cur == null) return;

      if (cur is Map) {
        final m = _toMap(cur);
        if (m.containsKey('jenis_bantuan') && (m.containsKey('tahun') || m.containsKey('bulan'))) {
          out.add(m);
        }
        for (final v in m.values) {
          walk(v);
        }
        return;
      }

      if (cur is List) {
        for (final v in cur) {
          walk(v);
        }
        return;
      }
    }

    walk(node);
    return out;
  }

  _Extracted _extractProgram(
      _ProgramDef def,
      Map<String, dynamic> rootData,
      Map<String, dynamic> bansos,
      List<_FlatEntry> flatAll,
      ) {
    final fromList = _findProgramInAnyList(rootData, def) ?? _findProgramInAnyList(bansos, def);
    if (fromList != null) return fromList;

    final progMap = _findProgramMap(bansos, def.keys);
    if (progMap != null) {
      final stRaw = _pickAny(progMap, ['status', 'aktif', 'isactive', 'penerima', 'menerima', 'receive']);
      final prRaw = _pickAny(progMap, ['periode', 'period', 'bulan', 'tanggal', 'tahun']);
      final st = _parseBool(stRaw);
      final pr = _parsePeriod(prRaw);
      if (st != null || pr != null) return _Extracted(status: st, periode: pr);
    }

    for (final k in def.keys) {
      final v = bansos[k];
      if (v != null && v is! Map && v is! List) {
        final st = _parseBool(v);
        if (st != null) {
          final pr = _parsePeriod(_pickAny(bansos, _periodCandidates(def, k)));
          return _Extracted(status: st, periode: pr);
        }
      }
    }

    final stRaw = _pickAny(bansos, _statusCandidates(def)) ?? _pickAny(rootData, _statusCandidates(def));
    final prRaw =
        _pickAny(bansos, _periodCandidates(def, null)) ?? _pickAny(rootData, _periodCandidates(def, null));
    var st = _parseBool(stRaw);
    var pr = _parsePeriod(prRaw);
    if (st != null || pr != null) return _Extracted(status: st, periode: pr);

    final tokens = def.tokensNorm;

    dynamic bestStatus;
    dynamic bestPeriod;
    int bestStatusScore = -9999;
    int bestPeriodScore = -9999;

    for (final e in flatAll) {
      final key = e.keyNorm;
      final path = e.pathNorm;

      final hitProgram = tokens.any((t) => key.contains(t) || path.contains(t));
      if (!hitProgram) continue;

      if (_looksLikeStatusKey(key)) {
        final score = _scoreEntry(e, preferBansos: true, isStatus: true);
        if (score > bestStatusScore) {
          bestStatusScore = score;
          bestStatus = e.value;
        }
      }

      if (_looksLikePeriodKey(key)) {
        final score = _scoreEntry(e, preferBansos: true, isStatus: false);
        if (score > bestPeriodScore) {
          bestPeriodScore = score;
          bestPeriod = e.value;
        }
      }
    }

    st = _parseBool(bestStatus);
    pr = _parsePeriod(bestPeriod);

    return _Extracted(status: st, periode: pr);
  }

  List<String> _statusCandidates(_ProgramDef def) {
    final out = <String>[];
    for (final k in def.keys) {
      out.addAll([
        'status_$k',
        '${k}_status',
        'status$k',
        '${k}status',
        'is_$k',
        'is$k',
        'aktif_$k',
        '${k}_aktif',
      ]);
    }
    final l = def.label.toLowerCase();
    out.addAll([
      'status_$l',
      '${l}_status',
      'status$l',
      '${l}status',
      'aktif_$l',
      '${l}_aktif',
    ]);
    return out;
  }

  List<String> _periodCandidates(_ProgramDef def, String? keyHint) {
    final out = <String>[];
    final keys = keyHint != null ? [keyHint] : def.keys;
    for (final k in keys) {
      out.addAll([
        'periode_$k',
        '${k}_periode',
        'period_$k',
        '${k}_period',
        'bulan_$k',
        '${k}_bulan',
        'tahun_$k',
        '${k}_tahun',
        'tgl_$k',
        'tanggal_$k',
        '${k}_tanggal',
      ]);
    }
    final l = def.label.toLowerCase();
    out.addAll([
      'periode_$l',
      '${l}_periode',
      'period_$l',
      '${l}_period',
    ]);
    return out;
  }
}

// ---------------- HASIL CARD ----------------
class _ResultCard extends StatelessWidget {
  final _Beneficiary data;
  const _ResultCard({required this.data});

  @override
  Widget build(BuildContext context) {
    final avatarChar = data.nama.trim().isNotEmpty ? data.nama.trim()[0].toUpperCase() : 'A';
    final items = data.programs.values.toList();

    return Container(
      margin: const EdgeInsets.only(top: 6),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.95),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: Colors.black.withOpacity(0.06)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.10),
            blurRadius: 22,
            offset: const Offset(0, 14),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CircleAvatar(
                radius: 22,
                backgroundColor: const Color(0xFFD1FAE5),
                child: Text(
                  avatarChar,
                  style: const TextStyle(
                    color: Color(0xFF065F46),
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      data.nama,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w900,
                        color: Color(0xFF111827),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'NIK: ${data.nik}',
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.black.withOpacity(0.58),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (data.areaLine.trim().isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(
                        data.areaLine,
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.black.withOpacity(0.55),
                        ),
                      ),
                    ],
                    if (data.alamat.trim().isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(
                        data.alamat,
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.black.withOpacity(0.55),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Divider(color: Colors.black.withOpacity(0.08), height: 1),
          const SizedBox(height: 12),

          // ========= FIX UI OVERFLOW: Grid responsif (tinggi tile cukup) =========
          LayoutBuilder(
            builder: (context, c) {
              final w = c.maxWidth;

              // tinggi tile dibuat cukup untuk 2 baris + chip
              final double tileHeight = (w < 360) ? 132 : 124;

              return GridView.builder(
                itemCount: items.length,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  crossAxisSpacing: 12,
                  mainAxisSpacing: 12,
                  mainAxisExtent: tileHeight, // <= kunci agar tidak overflow
                ),
                itemBuilder: (_, i) => _ProgramTile(status: items[i]),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _ProgramTile extends StatelessWidget {
  final _ProgramStatus status;
  const _ProgramTile({required this.status});

  @override
  Widget build(BuildContext context) {
    final isYes = status.status == true;
    final chipBg = isYes ? const Color(0xFFE7F6EC) : const Color(0xFFFFE8E8);
    final chipFg = isYes ? const Color(0xFF067647) : const Color(0xFFB42318);

    return Container(
      padding: const EdgeInsets.all(10), // <= diperkecil sedikit agar aman di HP kecil
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.black.withOpacity(0.06)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            status.label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontWeight: FontWeight.w900,
              color: Color(0xFF111827),
              fontSize: 14,
            ),
          ),
          const SizedBox(height: 10),

          // ========= FIX RIGHT OVERFLOW: pakai Wrap, chip lebih ringkas =========
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 6,
            children: [
              Text(
                'Status:',
                style: TextStyle(
                  color: Colors.black.withOpacity(0.55),
                  fontSize: 12,
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: chipBg,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  isYes ? 'Ya' : 'Tidak',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: chipFg,
                    fontWeight: FontWeight.w900,
                    fontSize: 11,
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 8),

          // ========= FIX BOTTOM OVERFLOW: batasi 2 baris =========
          Text(
            'Periode: ${isYes ? (status.periode ?? '-') : '-'}',
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: Colors.black.withOpacity(0.55),
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }
}

class _InlineMessage extends StatelessWidget {
  final String text;
  final Color bg;
  final Color fg;
  final IconData icon;

  const _InlineMessage._({
    required this.text,
    required this.bg,
    required this.fg,
    required this.icon,
  });

  factory _InlineMessage.error(String text) => _InlineMessage._(
    text: text,
    bg: const Color(0xFFFFF3F3),
    fg: const Color(0xFFB42318),
    icon: Icons.info_outline_rounded,
  );

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: fg.withOpacity(0.18)),
      ),
      child: Row(
        children: [
          Icon(icon, color: fg),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: TextStyle(color: fg, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }
}

// ================= MODEL =================

class _Beneficiary {
  final String nik;
  final String nama;
  final String areaLine;
  final String alamat;
  final Map<String, _ProgramStatus> programs;

  _Beneficiary({
    required this.nik,
    required this.nama,
    required this.areaLine,
    required this.alamat,
    required this.programs,
  });
}

class _ProgramStatus {
  final String label;
  final bool? status;
  final String? periode;

  _ProgramStatus({
    required this.label,
    required this.status,
    required this.periode,
  });
}

class _ProgramDef {
  final String label;
  final List<String> keys;

  const _ProgramDef(this.label, {required this.keys});

  List<String> get tokensNorm {
    final out = <String>{};
    out.add(_norm(label));
    for (final k in keys) out.add(_norm(k));
    return out.toList();
  }
}

class _Extracted {
  final bool? status;
  final String? periode;
  const _Extracted({required this.status, required this.periode});
}

class _FlatEntry {
  final String path;
  final String key;
  final dynamic value;
  final String pathNorm;
  final String keyNorm;

  _FlatEntry({
    required this.path,
    required this.key,
    required this.value,
  })  : pathNorm = _norm(path),
        keyNorm = _norm(key);
}

class _BestPeriod {
  final int score;
  final String periode;
  const _BestPeriod({required this.score, required this.periode});
}

// ================= HELPERS =================

Map<String, dynamic> _toMap(dynamic v) {
  if (v is Map) {
    return v.map((k, val) => MapEntry(k.toString(), val));
  }
  return <String, dynamic>{};
}

dynamic _pickAny(Map<String, dynamic> map, List<String> keys) {
  for (final k in keys) {
    if (map.containsKey(k)) return map[k];

    final kk = map.keys.cast<String>().firstWhere(
          (x) => x.toLowerCase() == k.toLowerCase(),
      orElse: () => '',
    );
    if (kk.isNotEmpty) return map[kk];

    final target = _norm(k);
    for (final real in map.keys.cast<String>()) {
      if (_norm(real) == target) return map[real];
    }
  }
  return null;
}

String? _pickString(Map<String, dynamic> map, List<String> keys) {
  final v = _pickAny(map, keys);
  if (v == null) return null;
  if (v is String) return v;
  return v.toString();
}

Map<String, dynamic>? _firstMapByKeys(Map<String, dynamic> map, List<String> keys) {
  final v = _pickAny(map, keys);
  if (v == null) return null;
  final m = _toMap(v);
  return m.isEmpty ? null : m;
}

Map<String, dynamic>? _findProgramMap(Map<String, dynamic> container, List<String> keys) {
  for (final k in keys) {
    final v = _pickAny(container, [k]);
    if (v == null) continue;
    final m = _toMap(v);
    if (m.isNotEmpty) return m;
  }
  return null;
}

bool? _parseBool(dynamic v) {
  if (v == null) return null;
  if (v is bool) return v;
  if (v is num) return v != 0;
  if (v is String) {
    final s = v.trim().toLowerCase();
    if (['ya', 'iya', 'yes', 'y', 'true', '1', 'aktif', 'terdaftar', 'menerima', 'dapat'].contains(s)) return true;
    if (['tidak', 'no', 'n', 'false', '0', 'nonaktif', 'tidak terdaftar'].contains(s)) return false;
  }
  return null;
}

String? _parsePeriod(dynamic v) {
  if (v == null) return null;
  final s = v.toString().trim();
  if (s.isEmpty || s.toLowerCase() == 'null' || s == '-') return null;
  return s;
}

int? _toInt(dynamic v) {
  if (v == null) return null;
  if (v is int) return v;
  if (v is num) return v.toInt();
  final s = v.toString().trim();
  return int.tryParse(s);
}

List<String> _readStringList(dynamic v) {
  if (v == null) return [];
  if (v is List) {
    return v.where((e) => e != null).map((e) => e.toString()).toList();
  }
  if (v is Map) {
    final m = _toMap(v);
    final keys = m.keys.toList()
      ..sort((a, b) => (int.tryParse(a) ?? 0).compareTo(int.tryParse(b) ?? 0));
    return keys.map((k) => m[k].toString()).toList();
  }
  return [v.toString()];
}

String? _formatPeriod({int? bulan, int? tahun}) {
  if (bulan == null || tahun == null) return null;
  if (bulan < 1 || bulan > 12) return null;
  const months = ['JAN', 'FEB', 'MAR', 'APR', 'MAY', 'JUN', 'JUL', 'AUG', 'SEP', 'OCT', 'NOV', 'DEC'];
  return '${months[bulan - 1]} $tahun';
}

String _norm(String s) {
  final lower = s.toLowerCase();
  final buf = StringBuffer();
  for (final r in lower.runes) {
    final ch = String.fromCharCode(r);
    final ok = (ch.codeUnitAt(0) >= 97 && ch.codeUnitAt(0) <= 122) ||
        (ch.codeUnitAt(0) >= 48 && ch.codeUnitAt(0) <= 57);
    if (ok) buf.write(ch);
  }
  return buf.toString();
}

bool _looksLikeStatusKey(String keyNorm) {
  return keyNorm.contains('status') ||
      keyNorm.contains('aktif') ||
      keyNorm.contains('isactive') ||
      keyNorm.contains('penerima') ||
      keyNorm.contains('menerima');
}

bool _looksLikePeriodKey(String keyNorm) {
  return keyNorm.contains('periode') ||
      keyNorm.contains('period') ||
      keyNorm.contains('bulan') ||
      keyNorm.contains('tahun') ||
      keyNorm.contains('tanggal') ||
      keyNorm.contains('tgl');
}

int _scoreEntry(_FlatEntry e, {required bool preferBansos, required bool isStatus}) {
  int score = 0;
  if (preferBansos && e.pathNorm.contains('bansos')) score += 20;
  if (isStatus && _looksLikeStatusKey(e.keyNorm)) score += 15;
  if (!isStatus && _looksLikePeriodKey(e.keyNorm)) score += 15;

  score -= (e.path.split('/').length);
  if (e.keyNorm.startsWith(isStatus ? 'status' : 'periode')) score += 5;

  return score;
}

List<_FlatEntry> _flattenAny(dynamic node, [String basePath = '']) {
  final out = <_FlatEntry>[];

  void walk(dynamic cur, String path) {
    if (cur == null) return;

    if (cur is Map) {
      final m = _toMap(cur);
      for (final entry in m.entries) {
        final k = entry.key;
        final v = entry.value;
        final nextPath = path.isEmpty ? k : '$path/$k';
        out.add(_FlatEntry(path: nextPath, key: k, value: v));
        walk(v, nextPath);
      }
      return;
    }

    if (cur is List) {
      for (var i = 0; i < cur.length; i++) {
        final v = cur[i];
        final k = i.toString();
        final nextPath = path.isEmpty ? k : '$path/$k';
        out.add(_FlatEntry(path: nextPath, key: k, value: v));
        walk(v, nextPath);
      }
      return;
    }
  }

  walk(node, basePath);
  return out;
}

_Extracted? _findProgramInAnyList(dynamic node, _ProgramDef def) {
  final m = _toMap(node);
  if (m.isEmpty) return null;

  final targets = <String>{_norm(def.label), ...def.keys.map(_norm)};

  for (final v in m.values) {
    final obj = _toMap(v);
    if (obj.isEmpty) continue;

    final nameRaw = _pickAny(obj, ['nama', 'program', 'jenis', 'type', 'kategori']);
    final nameNorm = nameRaw == null ? '' : _norm(nameRaw.toString());
    final hit = targets.any((t) => nameNorm.contains(t) || t.contains(nameNorm));
    if (!hit) {
      final nested = _findProgramInAnyList(obj, def);
      if (nested != null) return nested;
      continue;
    }

    final stRaw = _pickAny(obj, ['status', 'aktif', 'isActive', 'penerima', 'menerima']);
    final prRaw = _pickAny(obj, ['periode', 'period', 'bulan', 'tanggal', 'tahun']);
    final st = _parseBool(stRaw);
    final pr = _parsePeriod(prRaw);
    return _Extracted(status: st, periode: pr);
  }

  return null;
}

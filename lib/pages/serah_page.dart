import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';

import '../services/auth_service.dart';
import '../services/firestore_service.dart';
import '../services/firestore_helper.dart';
import '../utils/dokumen_konveksi_pdf.dart';
import '../utils/excel_export.dart';

class BarangKeluarPage extends StatefulWidget {
  const BarangKeluarPage({super.key});

  @override
  State<BarangKeluarPage> createState() => _BarangKeluarPageState();
}

class _BarangKeluarPageState extends State<BarangKeluarPage> {
  String _searchProses = '';
  String? _filterKonveksi;
  String? _filterJenisBarang;
  String? _filterUkuran;
  String? _filterWarna;

  @override
  Widget build(BuildContext context) {
    final isKonveksi = AuthService.isKonveksi();
    final penyerahanTab = StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: FirestoreService.getPenyerahanKonveksi(
        ownOnly: AuthService.isKonveksi(),
      ),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Text('Gagal memuat data penyerahan:\n${snapshot.error}'),
            ),
          );
        }
        if (snapshot.connectionState == ConnectionState.waiting &&
            !snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final docs = [...?snapshot.data?.docs];
        docs.sort((a, b) {
          final waktuA = a.data()['waktu'];
          final waktuB = b.data()['waktu'];
          final dateA = waktuA is Timestamp ? waktuA.toDate() : DateTime(0);
          final dateB = waktuB is Timestamp ? waktuB.toDate() : DateTime(0);
          return dateB.compareTo(dateA);
        });
        if (docs.isEmpty) {
          return const Center(
            child: Text('Belum ada data penyerahan ke konveksi.'),
          );
        }

        return SingleChildScrollView(
          padding: const EdgeInsets.all(12),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: SizedBox(
              width: 1250,
              child: Table(
                border: TableBorder.all(color: Colors.grey.shade300),
                columnWidths: const {
                  0: FlexColumnWidth(0.7),
                  1: FlexColumnWidth(1.5),
                  2: FlexColumnWidth(1.6),
                  3: FlexColumnWidth(2),
                  4: FlexColumnWidth(1.3),
                  5: FlexColumnWidth(0.7),
                  6: FlexColumnWidth(1),
                  7: FlexColumnWidth(1.7),
                  8: FlexColumnWidth(1.2),
                  9: FlexColumnWidth(0.8),
                },
                children: [
                  TableRow(
                    decoration: BoxDecoration(color: Colors.blue.shade700),
                    children: [
                      _header('No'),
                      _header('Nomor Penyerahan'),
                      _header('Tanggal Ambil'),
                      _header('Nama Konveksi'),
                      _header('Nama Barang'),
                      _header('Warna Barang'),
                      _header('Jumlah'),
                      _header('Ukuran'),
                      _header('Keterangan'),
                      _header(AuthService.isKonveksi() ? 'Status' : 'Aksi'),
                    ],
                  ),
                  ...docs.asMap().entries.map((entry) {
                    final index = entry.key;
                    final doc = entry.value;
                    final data = doc.data();
                    final tanggal = _formatTanggal(data['waktu']);
                    final nomor =
                        (data['nomorPenyerahan'] ?? 'SJ-${doc.id}').toString();
                    final konveksi = (data['konveksi'] ?? '-').toString();
                    final konveksiEmail =
                        (data['konveksiEmail'] ?? '').toString();
                    final nama =
                        (data['nama_barang'] ?? data['namaBarang'] ?? '-')
                            .toString();
                    final jumlah = (data['jumlah'] ?? 0).toString();
                    final warna = (data['warna'] ?? '').toString();
                    final ukuran = (data['ukuran'] ?? '-').toString();
                    final keterangan = (data['keterangan'] ?? '-').toString();
                    final status =
                        data['status'] == 'selesai' ||
                                data['status'] == 'diterima'
                            ? 'Selesai'
                            : 'Menunggu';

                    return TableRow(
                      decoration: BoxDecoration(
                        color:
                            index.isEven ? Colors.grey.shade50 : Colors.white,
                      ),
                      children: [
                        _cell('${index + 1}', center: true),
                        _cell(nomor),
                        _cell(tanggal, center: true),
                        _cell(konveksi),
                        _cell(nama),
                        _cell(warna.isEmpty ? 'Diisi saat terima' : warna),
                        _cell(jumlah, center: true),
                        _cell(ukuran, center: true),
                        _cell(keterangan),
                        if (AuthService.isKonveksi())
                          _cell(status, center: true)
                        else
                          Padding(
                            padding: const EdgeInsets.all(4),
                            child: IconButton(
                              tooltip: 'Edit item penyerahan',
                              icon: const Icon(Icons.edit, size: 20),
                              onPressed:
                                  () => _dialogPenyerahan(
                                    penyerahanId: doc.id,
                                    nomor: nomor,
                                    konveksi: konveksi,
                                    konveksiEmail: konveksiEmail,
                                    jenisBarangId:
                                        (data['jenisBarangId'] ?? '')
                                            .toString(),
                                    namaBarang: nama,
                                    warna: warna,
                                    jumlah: jumlah,
                                    ukuran: ukuran,
                                    keterangan: keterangan,
                                    waktuLama:
                                        data['waktu'] is Timestamp
                                            ? (data['waktu'] as Timestamp)
                                                .toDate()
                                            : DateTime.now(),
                                  ),
                            ),
                          ),
                      ],
                    );
                  }),
                ],
              ),
            ),
          ),
        );
      },
    );
    return DefaultTabController(
      length: isKonveksi ? 1 : 3,
      child: Builder(
        builder: (context) {
          final tabController = DefaultTabController.of(context);
          return Scaffold(
            appBar: AppBar(
              title: Text(
                isKonveksi
                    ? 'Penyerahan untuk Konveksi Saya'
                    : 'Penyerahan ke Konveksi',
              ),
              bottom:
                  isKonveksi
                      ? null
                      : const TabBar(
                        tabs: [
                          Tab(text: 'Serah Barang'),
                          Tab(text: 'Ringkasan Proses'),
                          Tab(text: 'Pengaturan Jenis Barang'),
                        ],
                      ),
            ),
            body:
                isKonveksi
                    ? penyerahanTab
                    : TabBarView(
                      children: [
                        penyerahanTab,
                        _buildRingkasanProsesTab(),
                        _buildJenisBarangTab(),
                      ],
                    ),
            floatingActionButton:
                isKonveksi
                    ? null
                    : AnimatedBuilder(
                      animation: tabController,
                      builder: (context, _) {
                        if (tabController.index == 2) {
                          return FloatingActionButton.extended(
                            icon: const Icon(Icons.add),
                            label: const Text('Tambah Jenis'),
                            onPressed: () => _dialogJenisBarang(),
                          );
                        }
                        return FloatingActionButton(
                          tooltip: 'Buat penyerahan dengan banyak barang',
                          onPressed: () => _dialogPenyerahan(),
                          child: const Icon(Icons.add, color: Colors.green),
                        );
                      },
                    ),
          );
        },
      ),
    );
  }

  String _formatTanggal(dynamic value) {
    DateTime? tanggal;
    if (value is Timestamp) tanggal = value.toDate().toLocal();
    if (value is DateTime) tanggal = value.toLocal();
    if (tanggal == null) return '-';
    String p(int v) => v.toString().padLeft(2, '0');
    return '${p(tanggal.day)}/${p(tanggal.month)}/${tanggal.year} ${p(tanggal.hour)}:${p(tanggal.minute)}';
  }

  Widget _header(String value) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 12),
    child: Text(
      value,
      style: const TextStyle(
        color: Colors.white,
        fontWeight: FontWeight.bold,
        fontSize: 12,
      ),
      textAlign: TextAlign.center,
    ),
  );

  Widget _cell(String value, {bool center = false}) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 10),
    child: Text(
      value,
      style: const TextStyle(fontSize: 12),
      textAlign: center ? TextAlign.center : TextAlign.left,
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
    ),
  );

  Widget _buildRingkasanProsesTab() {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: FirestoreService.getPenyerahanKonveksi(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Text('Gagal memuat ringkasan proses:\n${snapshot.error}'),
            ),
          );
        }
        if (snapshot.connectionState == ConnectionState.waiting &&
            !snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }

        late final List<_PenyerahanProses> semuaProses;
        try {
          semuaProses =
              (snapshot.data?.docs ?? [])
                  .map(_PenyerahanProses.fromDocument)
                  .where((item) => !item.selesai && item.sisa > 0)
                  .toList();
        } catch (error) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Text('Gagal menghitung sisa barang di konveksi:\n$error'),
            ),
          );
        }
        final proses =
            semuaProses
                .where(
                  (item) =>
                      (_filterKonveksi == null ||
                          item.konveksi == _filterKonveksi) &&
                      (_filterJenisBarang == null ||
                          item.namaBarang == _filterJenisBarang) &&
                      (_filterUkuran == null || item.ukuran == _filterUkuran) &&
                      (_filterWarna == null ||
                          item.warnaLabel == _filterWarna) &&
                      _matchesSearch(item, _searchProses),
                )
                .toList()
              ..sort((a, b) {
                final byKonveksi = a.konveksi.compareTo(b.konveksi);
                if (byKonveksi != 0) return byKonveksi;
                final byJenis = a.namaBarang.compareTo(b.namaBarang);
                if (byJenis != 0) return byJenis;
                return a.ukuran.compareTo(b.ukuran);
              });

        final totalSisa = proses.fold<num>(
          0,
          (total, item) => total + item.sisa,
        );
        final jenisDanUkuran = <String, num>{};
        for (final item in proses) {
          final key = '${item.namaBarang}\u0000${item.ukuran}';
          jenisDanUkuran.update(
            key,
            (jumlah) => jumlah + item.sisa,
            ifAbsent: () => item.sisa,
          );
        }
        final ringkasan =
            jenisDanUkuran.entries.toList()
              ..sort((a, b) => a.key.compareTo(b.key));

        final konveksiOptions = _filterOptions(
          semuaProses,
          (item) => item.konveksi,
        );
        final jenisOptions = _filterOptions(
          semuaProses,
          (item) => item.namaBarang,
        );
        final ukuranOptions = _filterOptions(
          semuaProses,
          (item) => item.ukuran,
        );
        final warnaOptions = _filterOptions(
          semuaProses,
          (item) => item.warnaLabel,
        );

        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                _summaryCard(
                  'Belum kembali ke gudang',
                  '${_formatQuantity(totalSisa)} pcs',
                  Icons.inventory_2_outlined,
                  Colors.deepOrange,
                ),
                _summaryCard(
                  'Jenis barang',
                  '${ringkasan.length}',
                  Icons.category_outlined,
                  Colors.indigo,
                ),
                _summaryCard(
                  'Konveksi aktif',
                  '${proses.map((item) => item.konveksi).toSet().length}',
                  Icons.factory_outlined,
                  Colors.teal,
                ),
              ],
            ),
            const SizedBox(height: 16),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Expanded(
                          child: Text(
                            'Filter dan pencarian barang proses',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        FilledButton.icon(
                          onPressed:
                              proses.isEmpty
                                  ? null
                                  : () => _exportProsesExcel(proses),
                          icon: const Icon(Icons.download),
                          label: const Text('Export Excel'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      decoration: InputDecoration(
                        prefixIcon: const Icon(Icons.search),
                        labelText: 'Cari nama konveksi, barang, ukuran, warna',
                        border: const OutlineInputBorder(),
                        suffixIcon:
                            _searchProses.isEmpty
                                ? null
                                : IconButton(
                                  tooltip: 'Hapus pencarian',
                                  onPressed:
                                      () => setState(() => _searchProses = ''),
                                  icon: const Icon(Icons.clear),
                                ),
                      ),
                      onChanged:
                          (value) => setState(() => _searchProses = value),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 12,
                      runSpacing: 12,
                      children: [
                        _filterDropdown(
                          label: 'Nama konveksi',
                          options: konveksiOptions,
                          selected: _filterKonveksi,
                          onChanged:
                              (value) =>
                                  setState(() => _filterKonveksi = value),
                        ),
                        _filterDropdown(
                          label: 'Jenis barang',
                          options: jenisOptions,
                          selected: _filterJenisBarang,
                          onChanged:
                              (value) =>
                                  setState(() => _filterJenisBarang = value),
                        ),
                        _filterDropdown(
                          label: 'Ukuran',
                          options: ukuranOptions,
                          selected: _filterUkuran,
                          onChanged:
                              (value) => setState(() => _filterUkuran = value),
                        ),
                        _filterDropdown(
                          label: 'Warna barang',
                          options: warnaOptions,
                          selected: _filterWarna,
                          onChanged:
                              (value) => setState(() => _filterWarna = value),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Ringkasan sisa per jenis barang dan ukuran',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            _buildRingkasanJenisTable(ringkasan),
            const SizedBox(height: 16),
            Text(
              'Rincian yang masih diproses (${proses.length})',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            _buildRincianProsesTable(proses),
          ],
        );
      },
    );
  }

  bool _matchesSearch(_PenyerahanProses item, String query) {
    final normalizedQuery = query.trim().toLowerCase();
    if (normalizedQuery.isEmpty) return true;
    return [
      item.konveksi,
      item.namaBarang,
      item.ukuran,
      item.warnaLabel,
      item.nomor,
    ].any((value) => value.toLowerCase().contains(normalizedQuery));
  }

  List<String> _filterOptions(
    List<_PenyerahanProses> items,
    String Function(_PenyerahanProses) getValue,
  ) {
    return items.map(getValue).toSet().toList()..sort();
  }

  Widget _filterDropdown({
    required String label,
    required List<String> options,
    required String? selected,
    required ValueChanged<String?> onChanged,
  }) {
    return SizedBox(
      width: 220,
      child: DropdownButtonFormField<String>(
        initialValue: options.contains(selected) ? selected : null,
        decoration: InputDecoration(
          labelText: label,
          border: const OutlineInputBorder(),
        ),
        hint: const Text('Semua'),
        items: [
          const DropdownMenuItem<String>(value: null, child: Text('Semua')),
          ...options.map(
            (option) => DropdownMenuItem(value: option, child: Text(option)),
          ),
        ],
        onChanged: onChanged,
      ),
    );
  }

  Widget _summaryCard(String title, String value, IconData icon, Color color) {
    return SizedBox(
      width: 250,
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              CircleAvatar(
                backgroundColor: color.withValues(alpha: 0.12),
                child: Icon(icon, color: color),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: const TextStyle(fontSize: 12)),
                    const SizedBox(height: 4),
                    Text(
                      value,
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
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

  Widget _buildRingkasanJenisTable(List<MapEntry<String, num>> rows) {
    if (rows.isEmpty) {
      return const Card(
        child: Padding(
          padding: EdgeInsets.all(20),
          child: Center(child: Text('Tidak ada barang yang sedang diproses.')),
        ),
      );
    }

    return Card(
      clipBehavior: Clip.antiAlias,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: SizedBox(
          width: 680,
          child: Table(
            border: TableBorder.all(color: Colors.grey.shade300),
            columnWidths: const {
              0: FlexColumnWidth(0.7),
              1: FlexColumnWidth(2.4),
              2: FlexColumnWidth(1),
              3: FlexColumnWidth(1.3),
            },
            children: [
              TableRow(
                decoration: BoxDecoration(color: Colors.indigo.shade700),
                children: [
                  _header('No'),
                  _header('Jenis Barang'),
                  _header('Ukuran'),
                  _header('Sisa (pcs)'),
                ],
              ),
              ...rows.asMap().entries.map((entry) {
                final parts = entry.value.key.split('\u0000');
                return TableRow(
                  decoration: BoxDecoration(
                    color:
                        entry.key.isEven ? Colors.grey.shade50 : Colors.white,
                  ),
                  children: [
                    _cell('${entry.key + 1}', center: true),
                    _cell(parts.first),
                    _cell(parts.last, center: true),
                    _cell(_formatQuantity(entry.value.value), center: true),
                  ],
                );
              }),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildRincianProsesTable(List<_PenyerahanProses> rows) {
    if (rows.isEmpty) {
      return const Card(
        child: Padding(
          padding: EdgeInsets.all(20),
          child: Center(child: Text('Tidak ada hasil untuk filter ini.')),
        ),
      );
    }

    return Card(
      clipBehavior: Clip.antiAlias,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: SizedBox(
          width: 1420,
          child: Table(
            border: TableBorder.all(color: Colors.grey.shade300),
            columnWidths: const {
              0: FlexColumnWidth(0.5),
              1: FlexColumnWidth(1.6),
              2: FlexColumnWidth(1.8),
              3: FlexColumnWidth(1.6),
              4: FlexColumnWidth(1),
              5: FlexColumnWidth(1.2),
              6: FlexColumnWidth(1),
              7: FlexColumnWidth(1),
              8: FlexColumnWidth(1),
              9: FlexColumnWidth(1.2),
            },
            children: [
              TableRow(
                decoration: BoxDecoration(color: Colors.blue.shade700),
                children: [
                  _header('No'),
                  _header('Nomor Penyerahan'),
                  _header('Nama Konveksi'),
                  _header('Jenis Barang'),
                  _header('Ukuran'),
                  _header('Warna'),
                  _header('Diserahkan'),
                  _header('Diterima'),
                  _header('Sisa (pcs)'),
                  _header('Status'),
                ],
              ),
              ...rows.asMap().entries.map((entry) {
                final item = entry.value;
                return TableRow(
                  decoration: BoxDecoration(
                    color:
                        entry.key.isEven ? Colors.grey.shade50 : Colors.white,
                  ),
                  children: [
                    _cell('${entry.key + 1}', center: true),
                    _cell(item.nomor),
                    _cell(item.konveksi),
                    _cell(item.namaBarang),
                    _cell(item.ukuran, center: true),
                    _cell(item.warnaLabel, center: true),
                    _cell(_formatQuantity(item.jumlah), center: true),
                    _cell(_formatQuantity(item.jumlahDiterima), center: true),
                    _cell(_formatQuantity(item.sisa), center: true),
                    _cell(
                      item.jumlahDiterima > 0
                          ? 'Diterima sebagian'
                          : 'Diproses',
                      center: true,
                    ),
                  ],
                );
              }),
            ],
          ),
        ),
      ),
    );
  }

  String _formatQuantity(num value) =>
      NumberFormat.decimalPattern('id_ID').format(value);

  Future<void> _exportProsesExcel(List<_PenyerahanProses> items) async {
    try {
      await exportPenyerahanKonveksiExcel(
        items.map((item) => item.toExcelRow()).toList(),
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Excel barang proses berhasil dibuat.')),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal membuat Excel barang proses: $error')),
      );
    }
  }

  Widget _buildJenisBarangTab() {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: FirestoreService.getJenisBarangKonveksi(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Center(
            child: Text('Gagal memuat jenis barang: ${snapshot.error}'),
          );
        }

        if (snapshot.connectionState == ConnectionState.waiting &&
            !snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final docs = snapshot.data?.docs ?? [];

        return SingleChildScrollView(
          padding: const EdgeInsets.all(12),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: SizedBox(
              width: 760,
              child: Table(
                border: TableBorder.all(color: Colors.grey.shade300),
                columnWidths: const {
                  0: FlexColumnWidth(0.7),
                  1: FlexColumnWidth(2.4),
                  2: FlexColumnWidth(1.2),
                  3: FlexColumnWidth(1.5),
                  4: FlexColumnWidth(0.8),
                },
                children: [
                  TableRow(
                    decoration: BoxDecoration(color: Colors.blue.shade700),
                    children: [
                      _header('No'),
                      _header('Nama Barang'),
                      _header('Ukuran'),
                      _header('Harga'),
                      _header('Aksi'),
                    ],
                  ),
                  if (docs.isEmpty)
                    TableRow(
                      children: [
                        _cell('-', center: true),
                        _cell('Belum ada jenis barang'),
                        _cell('-', center: true),
                        _cell('-', center: true),
                        const SizedBox.shrink(),
                      ],
                    ),
                  ...docs.asMap().entries.map((entry) {
                    final index = entry.key;
                    final doc = entry.value;
                    final data = doc.data();
                    final harga = data['harga'];
                    return TableRow(
                      decoration: BoxDecoration(
                        color:
                            index.isEven ? Colors.grey.shade50 : Colors.white,
                      ),
                      children: [
                        _cell('${index + 1}', center: true),
                        _cell((data['namaBarang'] ?? '-').toString()),
                        _cell((data['ukuran'] ?? '-').toString(), center: true),
                        _cell(
                          _formatHarga(harga is num ? harga : 0),
                          center: true,
                        ),
                        Padding(
                          padding: const EdgeInsets.all(4),
                          child: IconButton(
                            tooltip: 'Edit jenis barang',
                            icon: const Icon(Icons.edit_outlined, size: 20),
                            onPressed:
                                () => _dialogJenisBarang(
                                  jenisId: doc.id,
                                  namaBarang:
                                      (data['namaBarang'] ?? '').toString(),
                                  ukuran: (data['ukuran'] ?? '').toString(),
                                  harga: harga is num ? harga : 0,
                                ),
                          ),
                        ),
                      ],
                    );
                  }),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  String _formatHarga(num harga) {
    return NumberFormat.currency(
      locale: 'id_ID',
      symbol: 'Rp ',
      decimalDigits: 0,
    ).format(harga);
  }

  Future<void> _dialogJenisBarang({
    String? jenisId,
    String namaBarang = '',
    String ukuran = '',
    num harga = 0,
  }) async {
    final namaController = TextEditingController(text: namaBarang);
    final ukuranController = TextEditingController(text: ukuran);
    final hargaController = TextEditingController(text: harga.toString());
    try {
      final saved = await showDialog<bool>(
        context: context,
        builder:
            (dialogContext) => AlertDialog(
              title: Text(
                jenisId == null ? 'Tambah Jenis Barang' : 'Edit Jenis Barang',
              ),
              content: SizedBox(
                width: 420,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(
                      controller: namaController,
                      textCapitalization: TextCapitalization.words,
                      decoration: const InputDecoration(
                        labelText: 'Nama barang',
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: ukuranController,
                      textCapitalization: TextCapitalization.characters,
                      decoration: const InputDecoration(labelText: 'Ukuran'),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: hargaController,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Harga (Rp)',
                      ),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext, false),
                  child: const Text('Batal'),
                ),
                FilledButton(
                  onPressed: () {
                    final hargaValue = num.tryParse(
                      hargaController.text.trim(),
                    );
                    if (namaController.text.trim().isEmpty ||
                        ukuranController.text.trim().isEmpty ||
                        hargaValue == null ||
                        hargaValue < 0) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text(
                            'Nama barang, ukuran, dan harga valid wajib diisi.',
                          ),
                        ),
                      );
                      return;
                    }
                    Navigator.pop(dialogContext, true);
                  },
                  child: const Text('Simpan'),
                ),
              ],
            ),
      );
      if (saved != true) return;
      final hargaValue = num.parse(hargaController.text.trim());
      await FirestoreService.simpanJenisBarangKonveksi(
        jenisId: jenisId,
        namaBarang: namaController.text,
        ukuran: ukuranController.text,
        harga: hargaValue,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            jenisId == null
                ? 'Jenis barang berhasil ditambahkan.'
                : 'Jenis barang berhasil diperbarui.',
          ),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal menyimpan jenis barang: $error')),
      );
    } finally {
      namaController.dispose();
      ukuranController.dispose();
      hargaController.dispose();
    }
  }

  Future<void> _dialogPenyerahan({
    String? penyerahanId,
    String nomor = '',
    String konveksi = '',
    String konveksiEmail = '',
    String jenisBarangId = '',
    String namaBarang = '',
    String warna = '',
    String jumlah = '',
    String ukuran = '',
    String keterangan = '',
    DateTime? waktuLama,
  }) async {
    final sedangEdit = penyerahanId != null;
    late final List<Map<String, String>> akunKonveksi;
    late final List<_JenisBarangKonveksi> jenisBarang;
    try {
      akunKonveksi = await FirestoreService.getAkunKonveksi();
      final jenisDocs = await FirestoreService.listJenisBarangKonveksi();
      jenisBarang =
          jenisDocs
              .map(
                (doc) => _JenisBarangKonveksi.fromDocument(doc.id, doc.data()),
              )
              .toList();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Gagal memuat akun atau jenis barang: $error'),
          ),
        );
      }
      return;
    }
    if (!mounted) return;
    String? selectedKonveksiEmail =
        akunKonveksi.any((account) => account['email'] == konveksiEmail)
            ? konveksiEmail
            : null;
    final jenisLama =
        jenisBarang
            .where(
              (jenis) =>
                  jenis.namaBarang == namaBarang && jenis.ukuran == ukuran,
            )
            .toList();
    final initialJenisId =
        jenisBarang.any((jenis) => jenis.id == jenisBarangId)
            ? jenisBarangId
            : jenisLama.isEmpty
            ? null
            : jenisLama.first.id;
    final items = <_ItemPenyerahanForm>[
      _ItemPenyerahanForm(
        jenisId: initialJenisId,
        jumlah: jumlah,
        warna: warna,
        keterangan: keterangan == '-' ? '' : keterangan,
      ),
    ];

    void disposeItems() {
      for (final item in items) {
        item.dispose();
      }
    }

    await showDialog<void>(
      context: context,
      builder:
          (dialogContext) => StatefulBuilder(
            builder:
                (dialogContext, setDialogState) => AlertDialog(
                  scrollable: true,
                  title: Text(
                    sedangEdit
                        ? 'Edit Item Penyerahan'
                        : 'Penyerahan Banyak Barang',
                  ),
                  content: SizedBox(
                    width: 620,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Text(
                          'Satu nomor penyerahan dapat memuat beberapa jenis barang. Penyerahan ini tidak mengurangi stok gudang.',
                        ),
                        const SizedBox(height: 12),
                        DropdownButtonFormField<String>(
                          initialValue: selectedKonveksiEmail,
                          decoration: const InputDecoration(
                            labelText: 'Akun konveksi',
                          ),
                          hint: Text(
                            akunKonveksi.isEmpty
                                ? 'Belum ada akun ber-role konveksi'
                                : 'Pilih akun konveksi',
                          ),
                          items:
                              akunKonveksi
                                  .map(
                                    (account) => DropdownMenuItem(
                                      value: account['email'],
                                      child: Text(
                                        account['name']!.isEmpty
                                            ? account['email']!
                                            : '${account['name']} (${account['email']})',
                                      ),
                                    ),
                                  )
                                  .toList(),
                          onChanged:
                              (value) => setDialogState(
                                () => selectedKonveksiEmail = value,
                              ),
                        ),
                        const SizedBox(height: 12),
                        ...items.asMap().entries.map((entry) {
                          final index = entry.key;
                          final item = entry.value;
                          return Card(
                            margin: const EdgeInsets.only(bottom: 10),
                            child: Padding(
                              padding: const EdgeInsets.all(12),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          'Barang ${index + 1}',
                                          style: const TextStyle(
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ),
                                      if (!sedangEdit && items.length > 1)
                                        IconButton(
                                          tooltip: 'Hapus item',
                                          onPressed: () {
                                            setDialogState(() {
                                              items.removeAt(index).dispose();
                                            });
                                          },
                                          icon: const Icon(
                                            Icons.delete_outline,
                                            color: Colors.red,
                                          ),
                                        ),
                                    ],
                                  ),
                                  DropdownButtonFormField<String>(
                                    initialValue: item.jenisId,
                                    decoration: const InputDecoration(
                                      labelText: 'Jenis barang',
                                    ),
                                    hint: Text(
                                      jenisBarang.isEmpty
                                          ? 'Tambahkan jenis barang di Pengaturan'
                                          : 'Pilih jenis barang',
                                    ),
                                    items:
                                        jenisBarang
                                            .map(
                                              (jenis) => DropdownMenuItem(
                                                value: jenis.id,
                                                child: Text(
                                                  '${jenis.namaBarang} • ${jenis.ukuran}',
                                                ),
                                              ),
                                            )
                                            .toList(),
                                    onChanged:
                                        (value) => setDialogState(
                                          () => item.jenisId = value,
                                        ),
                                  ),
                                  if (item.jenisId != null) ...[
                                    const SizedBox(height: 4),
                                    Text(
                                      'Harga: ${_formatHarga(jenisBarang.firstWhere((jenis) => jenis.id == item.jenisId).harga)}',
                                      style:
                                          Theme.of(context).textTheme.bodySmall,
                                    ),
                                  ],
                                  const SizedBox(height: 6),
                                  TextField(
                                    controller: item.warnaCtrl,
                                    textCapitalization:
                                        TextCapitalization.words,
                                    decoration: const InputDecoration(
                                      labelText: 'Warna barang (opsional)',
                                      helperText:
                                          'Jika warna campur, isi warna saat menerima barang.',
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Row(
                                    children: [
                                      Expanded(
                                        child: TextField(
                                          controller: item.jumlahCtrl,
                                          keyboardType: TextInputType.number,
                                          decoration: const InputDecoration(
                                            labelText: 'Jumlah (pcs)',
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 6),
                                  TextField(
                                    controller: item.keteranganCtrl,
                                    textCapitalization:
                                        TextCapitalization.sentences,
                                    maxLines: 2,
                                    decoration: const InputDecoration(
                                      labelText: 'Keterangan (opsional)',
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        }),
                        if (!sedangEdit)
                          OutlinedButton.icon(
                            onPressed:
                                () => setDialogState(
                                  () => items.add(_ItemPenyerahanForm()),
                                ),
                            icon: const Icon(Icons.add),
                            label: const Text('Tambah Barang'),
                          ),
                      ],
                    ),
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(dialogContext),
                      child: const Text('Batal'),
                    ),
                    FilledButton(
                      onPressed: () async {
                        final akunTerpilih =
                            selectedKonveksiEmail == null
                                ? null
                                : akunKonveksi.firstWhere(
                                  (account) =>
                                      account['email'] == selectedKonveksiEmail,
                                  orElse: () => <String, String>{},
                                );
                        if (akunTerpilih == null || akunTerpilih.isEmpty) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Pilih akun konveksi.'),
                            ),
                          );
                          return;
                        }
                        final namaKonveksi =
                            akunTerpilih['name']!.isEmpty
                                ? akunTerpilih['email']!
                                : akunTerpilih['name']!;
                        final dataItems = <Map<String, dynamic>>[];
                        for (var i = 0; i < items.length; i++) {
                          final item = items[i];
                          final qty = int.tryParse(item.jumlahCtrl.text.trim());
                          final jenisCocok =
                              jenisBarang
                                  .where((jenis) => jenis.id == item.jenisId)
                                  .toList();
                          final jenis =
                              jenisCocok.isEmpty ? null : jenisCocok.first;
                          if (jenis == null ||
                              qty == null ||
                              qty <= 0 ||
                              item.jenisId == null) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  'Pilih jenis barang dan masukkan jumlah (> 0) pada Barang ${i + 1}.',
                                ),
                              ),
                            );
                            return;
                          }
                          dataItems.add({
                            'jenisBarangId': jenis.id,
                            'namaBarang': jenis.namaBarang,
                            'jumlah': qty,
                            'ukuran': jenis.ukuran,
                            'harga': jenis.harga,
                            'warna': item.warnaCtrl.text.trim(),
                            'keterangan': item.keteranganCtrl.text.trim(),
                          });
                        }

                        try {
                          if (sedangEdit) {
                            final waktuRevisi = DateTime.now();
                            final item = dataItems.single;
                            await FirestoreService.updatePenyerahanKonveksi(
                              penyerahanId: penyerahanId,
                              namaBarang: item['namaBarang'] as String,
                              jumlah: item['jumlah'] as int,
                              jenisId: item['jenisBarangId'] as String,
                              harga: item['harga'] as num,
                              warna: item['warna'] as String,
                              konveksi: namaKonveksi,
                              konveksiEmail: akunTerpilih['email']!,
                              konveksiUid: akunTerpilih['uid']!,
                              ukuran: item['ukuran'] as String,
                              keterangan: item['keterangan'] as String,
                            );
                            try {
                              await cetakKuitansiRevisiKonveksi(
                                nomor: nomor,
                                konveksiLama: konveksi,
                                namaBarangLama: namaBarang,
                                jumlahLama: int.tryParse(jumlah) ?? 0,
                                warnaLama: warna,
                                ukuranLama: ukuran,
                                keteranganLama: keterangan,
                                waktuLama: waktuLama ?? waktuRevisi,
                                konveksiBaru: namaKonveksi,
                                namaBarangBaru: item['namaBarang'] as String,
                                jumlahBaru: item['jumlah'] as int,
                                warnaBaru: item['warna'] as String,
                                ukuranBaru: item['ukuran'] as String,
                                keteranganBaru: item['keterangan'] as String,
                                waktuRevisi: waktuRevisi,
                              );
                            } catch (printError) {
                              if (mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      'Data direvisi, tetapi PDF revisi gagal dibuka: $printError',
                                    ),
                                  ),
                                );
                              }
                            }
                          } else {
                            final waktu = DateTime.now();
                            final nomorBaru =
                                'SJ-${DateFormat('yyyyMMdd-HHmmss-SSS').format(waktu)}';
                            await FirestoreService.barangKeluarBanyak(
                              nomorPenyerahan: nomorBaru,
                              konveksi: namaKonveksi,
                              konveksiEmail: akunTerpilih['email']!,
                              konveksiUid: akunTerpilih['uid']!,
                              items: dataItems,
                              waktu: Timestamp.fromDate(waktu),
                            );
                            try {
                              await cetakSuratJalanKonveksiBanyak(
                                nomor: nomorBaru,
                                konveksi: namaKonveksi,
                                items: dataItems,
                                waktu: waktu,
                              );
                            } catch (printError) {
                              if (mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      'Data tersimpan, tetapi PDF surat jalan gagal dibuka: $printError',
                                    ),
                                  ),
                                );
                              }
                            }
                          }

                          if (!mounted || !dialogContext.mounted) return;
                          Navigator.pop(dialogContext);
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                sedangEdit
                                    ? 'Item penyerahan berhasil diperbarui.'
                                    : 'Penyerahan berhasil disimpan.',
                              ),
                            ),
                          );
                        } catch (e) {
                          if (!mounted) return;
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text('Gagal menyimpan penyerahan: $e'),
                            ),
                          );
                        }
                      },
                      child: Text(
                        sedangEdit ? 'Simpan Perubahan' : 'Simpan Penyerahan',
                      ),
                    ),
                  ],
                ),
          ),
    );
    disposeItems();
  }
}

class _ItemPenyerahanForm {
  _ItemPenyerahanForm({
    this.jenisId,
    String jumlah = '',
    String warna = '',
    String keterangan = '',
  }) {
    jumlahCtrl.text = jumlah;
    warnaCtrl.text = warna;
    keteranganCtrl.text = keterangan;
  }

  String? jenisId;
  final jumlahCtrl = TextEditingController();
  final warnaCtrl = TextEditingController();
  final keteranganCtrl = TextEditingController();

  void dispose() {
    jumlahCtrl.dispose();
    warnaCtrl.dispose();
    keteranganCtrl.dispose();
  }
}

class _JenisBarangKonveksi {
  const _JenisBarangKonveksi({
    required this.id,
    required this.namaBarang,
    required this.ukuran,
    required this.harga,
  });

  factory _JenisBarangKonveksi.fromDocument(
    String id,
    Map<String, dynamic> data,
  ) {
    final harga = data['harga'];
    return _JenisBarangKonveksi(
      id: id,
      namaBarang: (data['namaBarang'] ?? '').toString(),
      ukuran: (data['ukuran'] ?? '').toString(),
      harga: harga is num ? harga : 0,
    );
  }

  final String id;
  final String namaBarang;
  final String ukuran;
  final num harga;
}

class _PenyerahanProses {
  const _PenyerahanProses({
    required this.nomor,
    required this.konveksi,
    required this.namaBarang,
    required this.ukuran,
    required this.warna,
    required this.jumlah,
    required this.jumlahDiterima,
    required this.selesai,
    required this.waktu,
  });

  factory _PenyerahanProses.fromDocument(
    QueryDocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data();
    final jumlah = data['jumlah'] ?? 0;
    final jumlahDiterima = data['jumlahDiterima'] ?? 0;
    if (jumlah is! num || jumlahDiterima is! num) {
      throw FormatException('Jumlah pada penyerahan ${doc.id} tidak valid.');
    }
    final satuan = (data['satuan'] ?? 'pcs').toString();
    final jumlahPcs = FirestoreHelper.convertQuantity(
      jumlah,
      fromUnit: satuan,
      toUnit: 'pcs',
    );
    final jumlahDiterimaPcs = FirestoreHelper.convertQuantity(
      jumlahDiterima,
      fromUnit: satuan,
      toUnit: 'pcs',
    );

    return _PenyerahanProses(
      nomor: (data['nomorPenyerahan'] ?? 'SJ-${doc.id}').toString(),
      konveksi: (data['konveksi'] ?? 'Tidak diketahui').toString(),
      namaBarang:
          (data['nama_barang'] ?? data['namaBarang'] ?? 'Tidak diketahui')
              .toString(),
      ukuran: (data['ukuran'] ?? '-').toString(),
      warna: (data['warna'] ?? '').toString().trim(),
      jumlah: jumlahPcs,
      jumlahDiterima: jumlahDiterimaPcs,
      selesai:
          data['status'] == 'selesai' ||
          data['status'] == 'diterima' ||
          data['diterimaAt'] is Timestamp,
      waktu:
          data['waktu'] is Timestamp
              ? (data['waktu'] as Timestamp).toDate()
              : null,
    );
  }

  final String nomor;
  final String konveksi;
  final String namaBarang;
  final String ukuran;
  final String warna;
  final num jumlah;
  final num jumlahDiterima;
  final bool selesai;
  final DateTime? waktu;

  num get sisa => (jumlah - jumlahDiterima).clamp(0, jumlah);

  String get warnaLabel => warna.isEmpty ? 'Belum ditentukan' : warna;

  Map<String, dynamic> toExcelRow() => {
    'nomor': nomor,
    'konveksi': konveksi,
    'namaBarang': namaBarang,
    'ukuran': ukuran,
    'warna': warnaLabel,
    'jumlah': jumlah,
    'jumlahDiterima': jumlahDiterima,
    'sisa': sisa,
    'status': jumlahDiterima > 0 ? 'Diterima sebagian' : 'Diproses',
    'waktu': waktu,
  };
}

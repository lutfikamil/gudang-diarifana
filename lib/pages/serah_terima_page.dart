import 'package:cloud_firestore/cloud_firestore.dart';

import '../utils/number_format.dart';
import '../utils/zebra_table.dart';

import 'package:material_ui/material_ui.dart';

import 'dart:typed_data';

import 'package:excel/excel.dart' as xls;
import 'package:file_saver/file_saver.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../services/auth_service.dart';
import '../services/serah_terima_service.dart';

class SerahTerimaPage extends StatefulWidget {
  const SerahTerimaPage({super.key});

  @override
  State<SerahTerimaPage> createState() => _SerahTerimaPageState();
}

class _SerahTerimaPageState extends State<SerahTerimaPage>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 3, vsync: this)
      ..addListener(_handleTabChange);
  }

  void _handleTabChange() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _tabs.removeListener(_handleTabChange);
    _tabs.dispose();
    super.dispose();
  }

  Future<void> _openForm() async {
    final index = _tabs.index;
    if (index == 0) {
      await showDialog<void>(
        context: context,
        builder: (_) => const _TerimaDialog(),
      );
    } else if (index == 1) {
      await showDialog<void>(
        context: context,
        builder: (_) => const _SerahDialog(),
      );
    } else {
      await showDialog<void>(
        context: context,
        builder: (_) => const _MasterDialog(),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Serah Terima Barang'),
        bottom: TabBar(
          controller: _tabs,
          isScrollable: true,
          tabs: const [
            Tab(text: 'Terima'),
            Tab(text: 'Serah'),
            Tab(text: 'Pengaturan'),
          ],
        ),
      ),
      floatingActionButton:
          _tabs.index == 2 && !AuthService.isOwner()
              ? null
              : FloatingActionButton.extended(
                onPressed: _openForm,
                icon: const Icon(Icons.add),
                label: Text(
                  _tabs.index == 0
                      ? 'Catat Terima'
                      : _tabs.index == 1
                      ? 'Catat Serah'
                      : 'Tambah Barang',
                ),
              ),
      body: TabBarView(
        controller: _tabs,
        children: const [_TerimaList(), _SerahList(), _MasterList()],
      ),
    );
  }
}

enum _UrutkanBarang { tanggal, nama, ukuran }

class _TerimaList extends StatefulWidget {
  const _TerimaList();
  @override
  State<_TerimaList> createState() => _TerimaListState();
}

class _TerimaListState extends State<_TerimaList> {
  _UrutkanBarang _urutkan = _UrutkanBarang.tanggal;

  @override
  Widget build(
    BuildContext context,
  ) => StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
    stream: SerahTerimaService.watchTerima(),
    builder: (context, snapshot) {
      if (snapshot.hasError) {
        return _ErrorView(message: snapshot.error.toString());
      }
      if (!snapshot.hasData) {
        return const Center(child: CircularProgressIndicator());
      }
      final allDocs = snapshot.data!.docs;
      // Ringkasan dihitung untuk minggu berjalan: Minggu sampai Sabtu.
      // Data transaksi lama tetap tersimpan; hanya periode ringkasannya yang berganti.
      final weekStart = _startOfCurrentWeekSunday(DateTime.now());
      final weekEnd = weekStart.add(const Duration(days: 7));
      final weeklyDocs =
          allDocs.where((doc) {
            final value = doc.data()['tanggal'];
            if (value is! Timestamp) return false;
            final date = value.toDate().toLocal();
            return !date.isBefore(weekStart) && date.isBefore(weekEnd);
          }).toList();

      // Penerimaan selesai tetap terlihat selama minggu berjalan.
      // Penerimaan lama yang belum selesai tetap ditampilkan agar bisa diproses.
      final docs =
          allDocs.where((doc) {
              final d = doc.data();
              final received = _number(d['jumlahDiterima']);
              final accounted =
                  _number(d['jumlahBarangJadi']) +
                  _number(d['jumlahRusak']) +
                  _number(d['jumlahKurang']);
              if (accounted < received) return true;
              final value = d['tanggal'];
              if (value is! Timestamp) return false;
              final date = value.toDate().toLocal();
              return !date.isBefore(weekStart) && date.isBefore(weekEnd);
            }).toList()
            ..sort((a, b) => _compareBarangDocs(a, b, _urutkan));
      // Ringkasan memakai seluruh transaksi minggu ini, termasuk yang sudah selesai.
      final totalReceived = weeklyDocs.fold<int>(
        0,
        (jumlahTerima, doc) =>
            jumlahTerima + _number(doc.data()['jumlahDiterima']),
      );
      final totalHanded = weeklyDocs.fold<int>(
        0,
        (jumlahJadi, doc) =>
            jumlahJadi +
            _number(doc.data()['jumlahBarangJadi']) +
            _number(doc.data()['jumlahRusak']),
      );
      final totalRemaining = weeklyDocs.fold<int>(0, (jumlahSisa, doc) {
        final d = doc.data();
        final remaining =
            _number(d['jumlahDiterima']) -
            _number(d['jumlahBarangJadi']) -
            _number(d['jumlahRusak']) -
            _number(d['jumlahKurang']);
        return jumlahSisa + (remaining < 0 ? 0 : remaining);
      });
      final totalsByName = _sumQuantityByName(weeklyDocs, 'jumlahDiterima');
      if (docs.isEmpty) {
        return Column(
          children: [
            _TerimaTotals(
              received: totalReceived,
              handed: totalHanded,
              remaining: totalRemaining,
              weekStart: weekStart,
            ),
            _NamaBarangSummary(totals: totalsByName),
            _ExportBar(
              title: 'Penerimaan Barang',
              onExcel:
                  () => _exportTable(
                    'Penerimaan Barang',
                    docs,
                    serah: false,
                    excel: true,
                    context: context,
                  ),
              onPdf:
                  () => _exportTable(
                    'Penerimaan Barang',
                    docs,
                    serah: false,
                    excel: false,
                    context: context,
                  ),
            ),
            const Expanded(
              child: _EmptyView(
                title: 'Tidak ada penerimaan untuk ditampilkan',
                message:
                    'Penerimaan selesai dari minggu sebelumnya disembunyikan.',
              ),
            ),
          ],
        );
      }
      final rows = <DataRow>[];
      for (var i = 0; i < docs.length; i++) {
        final doc = docs[i];
        final d = doc.data();
        final received = _number(d['jumlahDiterima']),
            finished = _number(d['jumlahBarangJadi']);
        final damaged = _number(d['jumlahRusak']),
            short = _number(d['jumlahKurang']);
        final accounted = finished + damaged + short;
        final isComplete = accounted >= received;
        final warnaKeterangan =
            (d['warnaKeteranganSnapshot'] ?? '').toString().trim();
        final warna =
            d['warnaModeSnapshot'] == 'campur'
                ? 'Campur${warnaKeterangan.isEmpty ? '' : ' • $warnaKeterangan'}'
                : (warnaKeterangan.isEmpty ? '-' : warnaKeterangan);
        final remaining = received - accounted;
        rows.add(
          DataRow(
            cells: [
              DataCell(Text('${i + 1}')),
              DataCell(Text(_date(d['tanggal']))),
              DataCell(Text('${d['namaBarangSnapshot'] ?? '-'}')),
              DataCell(Text('${d['ukuranSnapshot'] ?? '-'}')),
              DataCell(Text(warna)),
              DataCell(Text(formatAngka(received))),
              DataCell(Text(formatAngka(finished))),
              DataCell(Text(formatAngka(damaged))),
              DataCell(Text(formatAngka(short))),
              DataCell(Text(formatAngka(remaining < 0 ? 0 : remaining))),
              DataCell(Text(isComplete ? 'Selesai' : 'Proses')),
              DataCell(Text('${d['keterangan'] ?? '-'}')),
              DataCell(
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (AuthService.isOwner())
                      TextButton(
                        onPressed:
                            () => showDialog<void>(
                              context: context,
                              builder:
                                  (_) =>
                                      _TerimaEditDialog(id: doc.id, initial: d),
                            ),
                        child: const Text('Edit'),
                      ),
                    if (remaining > 0)
                      TextButton(
                        onPressed:
                            () => showDialog<void>(
                              context: context,
                              builder:
                                  (_) => _SerahDialog(initialReceiptId: doc.id),
                            ),
                        child: const Text('Serah'),
                      ),
                    if (!AuthService.isOwner() && remaining <= 0)
                      const Text('-'),
                  ],
                ),
              ),
            ],
          ),
        );
      }
      return Column(
        children: [
          _TerimaTotals(
            received: totalReceived,
            handed: totalHanded,
            remaining: totalRemaining,
            weekStart: weekStart,
          ),
          _NamaBarangSummary(totals: totalsByName),
          _ExportBar(
            title: 'Penerimaan Barang',
            sortValue: _urutkan,
            onSortChanged: (v) {
              if (v != null) setState(() => _urutkan = v);
            },
            onExcel:
                () => _exportTable(
                  'Penerimaan Barang',
                  docs,
                  serah: false,
                  excel: true,
                  context: context,
                ),
            onPdf:
                () => _exportTable(
                  'Penerimaan Barang',
                  docs,
                  serah: false,
                  excel: false,
                  context: context,
                ),
          ),
          Expanded(
            child: _ExcelTable(
              columns: const [
                DataColumn(label: Text('No')),
                DataColumn(label: Text('Tanggal')),
                DataColumn(label: Text('Nama Barang')),
                DataColumn(label: Text('Ukuran')),
                DataColumn(label: Text('Warna')),
                DataColumn(label: Text('Diterima'), numeric: true),
                DataColumn(label: Text('Diserahkan'), numeric: true),
                DataColumn(label: Text('Rijek'), numeric: true),
                DataColumn(label: Text('Kurang'), numeric: true),
                DataColumn(label: Text('Sisa Proses'), numeric: true),
                DataColumn(label: Text('Status')),
                DataColumn(label: Text('Keterangan')),
                DataColumn(label: Text('Aksi')),
              ],
              rows: zebraRows(context, rows),
            ),
          ),
        ],
      );
    },
  );
}

class _TerimaTotals extends StatelessWidget {
  const _TerimaTotals({
    required this.received,
    required this.handed,
    required this.remaining,
    required this.weekStart,
  });

  final int received;
  final int handed;
  final int remaining;
  final DateTime weekStart;

  @override
  Widget build(BuildContext context) {
    final weekEnd = weekStart.add(const Duration(days: 6));
    String dateLabel(DateTime date) =>
        '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';

    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 5, 8, 2),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 2, bottom: 4),
            child: Text(
              'Ringkasan minggu: ${dateLabel(weekStart)} – ${dateLabel(weekEnd)}',
              style: Theme.of(context).textTheme.labelSmall,
            ),
          ),
          Wrap(
            spacing: 6,
            runSpacing: 4,
            children: [
              _TerimaTotalCard(label: 'Diterima', value: received),
              _TerimaTotalCard(label: 'Diserahkan', value: handed),
              _TerimaTotalCard(label: 'Sisa', value: remaining),
            ],
          ),
        ],
      ),
    );
  }
}

class _TerimaTotalCard extends StatelessWidget {
  const _TerimaTotalCard({required this.label, required this.value});
  final String label;
  final int value;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 92,
    child: Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: Theme.of(context).textTheme.labelMedium),
            const SizedBox(height: 2),
            Text(
              formatAngka(value),
              style: Theme.of(
                context,
              ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
            ),
            // Text('pcs', style: Theme.of(context).textTheme.labelSmall),
          ],
        ),
      ),
    ),
  );
}

class _NamaBarangSummary extends StatelessWidget {
  const _NamaBarangSummary({required this.totals});

  final Map<String, int> totals;

  @override
  Widget build(BuildContext context) {
    if (totals.isEmpty) return const SizedBox.shrink();
    final entries =
        totals.entries.toList()
          ..sort((a, b) => a.key.toLowerCase().compareTo(b.key.toLowerCase()));
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 2, 8, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 4),
          Wrap(
            spacing: 6,
            runSpacing: 4,
            children: [
              for (final entry in entries)
                Chip(
                  visualDensity: VisualDensity.compact,
                  label: Text('${entry.key}: ${formatAngka(entry.value)}'),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SerahList extends StatefulWidget {
  const _SerahList();
  @override
  State<_SerahList> createState() => _SerahListState();
}

class _SerahListState extends State<_SerahList> {
  _UrutkanBarang _urutkan = _UrutkanBarang.tanggal;
  bool _customPeriod = false;
  DateTime? _customFrom;
  DateTime? _customTo;

  DateTime get _currentWeekStart => _startOfCurrentWeekSunday(DateTime.now());

  DateTime get _periodStart {
    final date =
        _customPeriod ? _customFrom ?? _currentWeekStart : _currentWeekStart;
    return DateTime(date.year, date.month, date.day);
  }

  DateTime get _periodEndExclusive {
    if (!_customPeriod) return _currentWeekStart.add(const Duration(days: 7));
    final date = _customTo ?? _currentWeekStart.add(const Duration(days: 6));
    return DateTime(
      date.year,
      date.month,
      date.day,
    ).add(const Duration(days: 1));
  }

  String _dateLabel(DateTime date) =>
      '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';

  Future<void> _pickCustomRange() async {
    final initialStart = _customFrom ?? _currentWeekStart;
    final initialEnd =
        _customTo ?? _currentWeekStart.add(const Duration(days: 6));
    final range = await showDateRangePicker(
      context: context,
      initialDateRange: DateTimeRange(start: initialStart, end: initialEnd),
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
      helpText: 'Pilih rentang tanggal',
      saveText: 'Gunakan tanggal',
    );
    if (range == null) return;
    setState(() {
      _customFrom = DateTime(
        range.start.year,
        range.start.month,
        range.start.day,
      );
      _customTo = DateTime(range.end.year, range.end.month, range.end.day);
      _customPeriod = true;
    });
  }

  Widget _periodControls() => Padding(
    padding: const EdgeInsets.fromLTRB(8, 8, 8, 2),
    child: Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 8,
      runSpacing: 4,
      children: [
        DropdownButton<bool>(
          value: _customPeriod,
          isDense: true,
          underline: const SizedBox.shrink(),
          items: const [
            DropdownMenuItem(value: false, child: Text('Mingguan')),
            DropdownMenuItem(value: true, child: Text('Custom')),
          ],
          onChanged: (custom) {
            if (custom == true) {
              _pickCustomRange();
            } else if (custom == false) {
              setState(() => _customPeriod = false);
            }
          },
        ),
        if (_customPeriod)
          OutlinedButton.icon(
            onPressed: _pickCustomRange,
            icon: const Icon(Icons.calendar_month, size: 18),
            label: Text(
              '${_dateLabel(_periodStart)} – ${_dateLabel(_periodEndExclusive.subtract(const Duration(days: 1)))}',
            ),
          )
        else
          Text(
            '${_dateLabel(_periodStart)} – ${_dateLabel(_periodEndExclusive.subtract(const Duration(days: 1)))}',
          ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    // Ambil data penerimaan sebagai sumber kolom "Diterima".
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: SerahTerimaService.watchTerima(),
      builder: (context, terimaSnapshot) {
        if (terimaSnapshot.hasError) {
          return _ErrorView(message: terimaSnapshot.error.toString());
        }
        if (!terimaSnapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final diterimaById = <String, int>{
          for (final receipt in terimaSnapshot.data!.docs)
            receipt.id: _number(receipt.data()['jumlahDiterima']),
        };

        return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: SerahTerimaService.watchSerah(),
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return _ErrorView(message: snapshot.error.toString());
            }
            if (!snapshot.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            final start = _periodStart;
            final endExclusive = _periodEndExclusive;
            final docs =
                snapshot.data!.docs.where((doc) {
                    final value = doc.data()['tanggal'];
                    if (value is! Timestamp) return false;
                    final date = value.toDate().toLocal();
                    return !date.isBefore(start) && date.isBefore(endExclusive);
                  }).toList()
                  ..sort((a, b) => _compareBarangDocs(a, b, _urutkan));
            final totalsByName = _sumQuantityByName(docs, 'jumlahBarangJadi');
            if (docs.isEmpty) {
              return Column(
                children: [
                  _periodControls(),
                  _NamaBarangSummary(totals: totalsByName),
                  _ExportBar(
                    title: 'Pengembalian Barang',
                    onExcel:
                        () => _exportTable(
                          'Pengembalian Barang',
                          docs,
                          serah: true,
                          diterimaById: diterimaById,
                          excel: true,
                          context: context,
                        ),
                    onPdf:
                        () => _exportTable(
                          'Pengembalian Barang',
                          docs,
                          serah: true,
                          diterimaById: diterimaById,
                          excel: false,
                          context: context,
                        ),
                  ),
                  const Expanded(
                    child: _EmptyView(
                      title: 'Belum ada pengembalian',
                      message: 'Catat barang jadi yang dikembalikan ke gudang.',
                    ),
                  ),
                ],
              );
            }

            final rows = <DataRow>[];
            for (var i = 0; i < docs.length; i++) {
              final doc = docs[i], d = doc.data();
              final diterima = _number(
                d['jumlahDiterimaSnapshot'] ??
                    diterimaById[d['penerimaanId']?.toString()],
              );
              rows.add(
                DataRow(
                  cells: [
                    DataCell(Text('${i + 1}')),
                    DataCell(Text(_date(d['tanggal']))),
                    DataCell(Text('${d['namaBarangSnapshot'] ?? '-'}')),
                    DataCell(Text('${d['ukuranSnapshot'] ?? '-'}')),
                    DataCell(Text(formatAngka(diterima))),
                    DataCell(Text(formatAngka(_number(d['jumlahBarangJadi'])))),
                    DataCell(Text(formatAngka(_number(d['jumlahRusak'])))),
                    DataCell(Text(formatAngka(_number(d['jumlahKurang'])))),
                    DataCell(
                      Text(
                        formatAngka(
                          _number(d['jumlahLebih'] ?? d['jumlahSelisih']),
                        ),
                      ),
                    ),
                    DataCell(Text(_rupiah(_number(d['hargaPerPcsSnapshot'])))),
                    DataCell(Text(_rupiah(_number(d['totalOngkos'])))),
                    DataCell(Text('${d['keteranganSelisih'] ?? '-'}')),
                    DataCell(
                      AuthService.isOwner()
                          ? TextButton(
                            onPressed:
                                () => showDialog<void>(
                                  context: context,
                                  builder:
                                      (_) => _SerahEditDialog(
                                        id: doc.id,
                                        initial: d,
                                      ),
                                ),
                            child: const Text('Edit'),
                          )
                          : const Text('-'),
                    ),
                  ],
                ),
              );
            }

            return Column(
              children: [
                _periodControls(),
                _NamaBarangSummary(totals: totalsByName),
                _ExportBar(
                  title: 'Penyerahan Barang',
                  sortValue: _urutkan,
                  onSortChanged: (v) {
                    if (v != null) setState(() => _urutkan = v);
                  },
                  onExcel:
                      () => _exportTable(
                        'Penyerahan Barang',
                        docs,
                        serah: true,
                        diterimaById: diterimaById,
                        excel: true,
                        context: context,
                      ),
                  onPdf:
                      () => _exportTable(
                        'Penyerahan Barang',
                        docs,
                        serah: true,
                        diterimaById: diterimaById,
                        excel: false,
                        context: context,
                      ),
                ),
                Expanded(
                  child: _ExcelTable(
                    columns: const [
                      DataColumn(label: Text('No')),
                      DataColumn(label: Text('Tanggal')),
                      DataColumn(label: Text('Nama Barang')),
                      DataColumn(label: Text('Ukuran')),
                      DataColumn(label: Text('Diterima'), numeric: true),
                      DataColumn(label: Text('Layak'), numeric: true),
                      DataColumn(label: Text('Rijek'), numeric: true),
                      DataColumn(label: Text('Kurang'), numeric: true),
                      DataColumn(label: Text('Lebih'), numeric: true),
                      DataColumn(label: Text('Harga / Pcs'), numeric: true),
                      DataColumn(label: Text('Ongkos'), numeric: true),
                      DataColumn(label: Text('Keterangan Selisih')),
                      DataColumn(label: Text('Edit')),
                    ],
                    rows: zebraRows(context, rows),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }
}

class _MasterList extends StatelessWidget {
  const _MasterList();

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: SerahTerimaService.watchMaster(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return _ErrorView(message: snapshot.error.toString());
        }
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final docs = [...snapshot.data!.docs]..sort(
          (a, b) => (a.data()['nama'] ?? '').toString().toLowerCase().compareTo(
            (b.data()['nama'] ?? '').toString().toLowerCase(),
          ),
        );
        if (docs.isEmpty) {
          return const _EmptyView(
            title: 'Master barang masih kosong',
            message: 'Tambahkan nama barang, ukuran, harga, dan tarif ongkos.',
          );
        }

        return _ExcelTable(
          columns: const [
            DataColumn(label: Text('No')),
            DataColumn(label: Text('Nama Barang')),
            DataColumn(label: Text('Ukuran')),
            DataColumn(label: Text('Harga / Pcs'), numeric: true),
            DataColumn(label: Text('Tarif Ongkos / Pcs'), numeric: true),
            DataColumn(label: Text('Status')),
            DataColumn(label: Text('Aksi')),
          ],
          rows: zebraRows(context, [
            for (var i = 0; i < docs.length; i++)
              (() {
                final doc = docs[i];
                final d = doc.data();
                final active = d['active'] != false;
                return DataRow(
                  cells: [
                    DataCell(Text('${i + 1}')),
                    DataCell(Text('${d['nama'] ?? '-'}')),
                    DataCell(Text('${d['ukuran'] ?? '-'}')),
                    DataCell(Text(_rupiah(_number(d['hargaPerPcs'])))),
                    DataCell(Text(_rupiah(_number(d['tarifOngkosPerPcs'])))),
                    DataCell(Text(active ? 'Aktif' : 'Nonaktif')),
                    DataCell(
                      AuthService.isOwner()
                          ? PopupMenuButton<String>(
                            onSelected: (value) async {
                              if (value == 'edit') {
                                await showDialog<void>(
                                  context: context,
                                  builder:
                                      (_) =>
                                          _MasterDialog(id: doc.id, initial: d),
                                );
                              } else {
                                await SerahTerimaService.setMasterActive(
                                  doc.id,
                                  !active,
                                );
                              }
                            },
                            itemBuilder:
                                (_) => [
                                  const PopupMenuItem(
                                    value: 'edit',
                                    child: Text('Ubah'),
                                  ),
                                  PopupMenuItem(
                                    value: 'toggle',
                                    child: Text(
                                      active ? 'Nonaktifkan' : 'Aktifkan',
                                    ),
                                  ),
                                ],
                          )
                          : const Text('-'),
                    ),
                  ],
                );
              })(),
          ]),
        );
      },
    );
  }
}

class _TerimaLine {
  String? masterId;
  String warnaMode = 'satu';
  final TextEditingController quantity = TextEditingController(text: '0');
  final TextEditingController warna = TextEditingController();
  void dispose() {
    quantity.dispose();
    warna.dispose();
  }
}

class _TerimaDialog extends StatefulWidget {
  const _TerimaDialog();
  @override
  State<_TerimaDialog> createState() => _TerimaDialogState();
}

class _TerimaDialogState extends State<_TerimaDialog> {
  final List<_TerimaLine> _lines = [_TerimaLine()];
  final _catatan = TextEditingController();
  DateTime _tanggal = DateTime.now();
  bool _saving = false;

  @override
  void dispose() {
    for (final line in _lines) {
      line.dispose();
    }
    _catatan.dispose();
    super.dispose();
  }

  void _message(String value) => ScaffoldMessenger.of(
    context,
  ).showSnackBar(SnackBar(content: Text(value)));

  Future<void> _save(
    List<QueryDocumentSnapshot<Map<String, dynamic>>> masters,
  ) async {
    final items = <Map<String, dynamic>>[];
    for (final line in _lines) {
      final matching = masters.where((e) => e.id == line.masterId).toList();
      final master = matching.isEmpty ? null : matching.first;
      final qty = int.tryParse(line.quantity.text.trim());
      if (master == null || qty == null || qty <= 0) {
        _message(
          'Pilih barang dan isi jumlah pcs yang benar pada setiap baris.',
        );
        return;
      }
      items.add({
        'masterBarangId': master.id,
        'nama': master.data()['nama'],
        'ukuran': master.data()['ukuran'],
        'hargaPerPcs': master.data()['hargaPerPcs'],
        'tarifOngkosPerPcs': master.data()['tarifOngkosPerPcs'],
        'jumlah': qty,
        'warnaMode': line.warnaMode,
        'warnaKeterangan': line.warna.text.trim(),
      });
    }
    setState(() => _saving = true);
    try {
      await SerahTerimaService.createTerimaBatch(
        items: items,
        tanggal: _tanggal,
        keterangan: _catatan.text,
      );
      if (mounted) Navigator.pop(context);
    } catch (e) {
      _message('Gagal menyimpan: $e');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(
    BuildContext context,
  ) => StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
    stream: SerahTerimaService.watchMaster(),
    builder: (context, snapshot) {
      final masters =
          snapshot.data?.docs
              .where((e) => e.data()['active'] != false)
              .toList() ??
          [];
      return AlertDialog(
        title: const Text('Catat Penerimaan Beberapa Barang'),
        content: SizedBox(
          width: 520,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (!snapshot.hasData) const LinearProgressIndicator(),
                ..._lines.asMap().entries.map((entry) {
                  final i = entry.key;
                  final line = entry.value;
                  return Card(
                    child: Padding(
                      padding: const EdgeInsets.all(8),
                      child: Column(
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  'Barang ${i + 1}',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                              if (_lines.length > 1)
                                IconButton(
                                  onPressed:
                                      () => setState(() {
                                        _lines.removeAt(i).dispose();
                                      }),
                                  icon: const Icon(Icons.delete_outline),
                                ),
                            ],
                          ),
                          DropdownButtonFormField<String>(
                            initialValue: line.masterId,
                            isExpanded: true,
                            decoration: const InputDecoration(
                              labelText: 'Barang / ukuran',
                            ),
                            items:
                                masters
                                    .map(
                                      (m) => DropdownMenuItem(
                                        value: m.id,
                                        child: Text(
                                          '${m.data()['nama']} • ${m.data()['ukuran']}',
                                        ),
                                      ),
                                    )
                                    .toList(),
                            onChanged: (v) => setState(() => line.masterId = v),
                          ),
                          TextField(
                            controller: line.quantity,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                              labelText: 'Jumlah potongan (pcs)',
                            ),
                          ),
                          DropdownButtonFormField<String>(
                            initialValue: line.warnaMode,
                            decoration: const InputDecoration(
                              labelText: 'Warna barang ini',
                            ),
                            items: const [
                              DropdownMenuItem(
                                value: 'satu',
                                child: Text('Satu warna'),
                              ),
                              DropdownMenuItem(
                                value: 'campur',
                                child: Text('Campur / beberapa warna'),
                              ),
                            ],
                            onChanged:
                                (v) => setState(
                                  () => line.warnaMode = v ?? 'satu',
                                ),
                          ),
                          TextField(
                            controller: line.warna,
                            decoration: InputDecoration(
                              labelText:
                                  line.warnaMode == 'campur'
                                      ? 'Rincian warna (contoh: hitam, navy, cream)'
                                      : 'Nama warna',
                              hintText:
                                  line.warnaMode == 'campur'
                                      ? 'Boleh isi beberapa warna'
                                      : 'Contoh: hitam',
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: () => setState(() => _lines.add(_TerimaLine())),
                    icon: const Icon(Icons.add),
                    label: const Text('Tambah penerimaan'),
                  ),
                ),
                TextField(
                  controller: _catatan,
                  decoration: const InputDecoration(
                    labelText: 'Keterangan (opsional)',
                  ),
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Tanggal penerimaan'),
                  subtitle: Text(_date(Timestamp.fromDate(_tanggal))),
                  trailing: IconButton(
                    icon: const Icon(Icons.calendar_month),
                    onPressed: () async {
                      final p = await showDatePicker(
                        context: context,
                        initialDate: _tanggal,
                        firstDate: DateTime(2020),
                        lastDate: DateTime(2100),
                      );
                      if (p != null) setState(() => _tanggal = p);
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: _saving ? null : () => Navigator.pop(context),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: _saving || masters.isEmpty ? null : () => _save(masters),
            child: Text(_saving ? 'Menyimpan...' : 'Simpan Semua'),
          ),
        ],
      );
    },
  );
}

class _SerahLine {
  String? receiptId;
  final jadi = TextEditingController(text: '0');
  final rusak = TextEditingController(text: '0');
  final kurang = TextEditingController(text: '0');
  final note = TextEditingController();
  final warna = TextEditingController();
  void dispose() {
    jadi.dispose();
    rusak.dispose();
    kurang.dispose();
    note.dispose();
    warna.dispose();
  }
}

class _SerahDialog extends StatefulWidget {
  const _SerahDialog({this.initialReceiptId});
  final String? initialReceiptId;
  @override
  State<_SerahDialog> createState() => _SerahDialogState();
}

class _SerahDialogState extends State<_SerahDialog> {
  final List<_SerahLine> _lines = [_SerahLine()];
  DateTime _tanggal = DateTime.now();
  bool _saving = false;
  bool _initialColorSynced = false;

  @override
  void initState() {
    super.initState();
    _lines.first.receiptId = widget.initialReceiptId;
  }

  @override
  void dispose() {
    for (final line in _lines) {
      line.dispose();
    }
    super.dispose();
  }

  void _message(String value) => ScaffoldMessenger.of(
    context,
  ).showSnackBar(SnackBar(content: Text(value)));

  Future<void> _save(
    List<QueryDocumentSnapshot<Map<String, dynamic>>> receipts,
  ) async {
    final items = <Map<String, dynamic>>[];
    for (final line in _lines) {
      final matching = receipts.where((e) => e.id == line.receiptId).toList();
      final receipt = matching.isEmpty ? null : matching.first;
      final good = int.tryParse(line.jadi.text) ?? -1;
      final reject = int.tryParse(line.rusak.text) ?? -1;
      final short = int.tryParse(line.kurang.text) ?? -1;
      if (receipt == null ||
          [good, reject, short].any((v) => v < 0) ||
          good + reject + short <= 0) {
        _message('Periksa pilihan transaksi dan jumlah pada setiap barang.');
        return;
      }
      items.add({
        'penerimaanId': receipt.id,
        'jumlahBarangJadi': good,
        'jumlahRusak': reject,
        'jumlahKurang': short,
        'warnaKeterangan': line.warna.text.trim(),
        'keteranganSelisih': line.note.text,
      });
    }
    setState(() => _saving = true);
    try {
      await SerahTerimaService.createSerahBatch(
        items: items,
        tanggal: _tanggal,
      );
      if (mounted) Navigator.pop(context);
    } catch (e) {
      _message('Gagal menyimpan: $e');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(
    BuildContext context,
  ) => StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
    stream: SerahTerimaService.watchTerima(),
    builder: (context, snapshot) {
      final receipts = snapshot.data?.docs ?? [];
      final available =
          receipts.where((doc) {
            final d = doc.data();
            final left =
                _number(d['jumlahDiterima']) -
                _number(d['jumlahBarangJadi']) -
                _number(d['jumlahRusak']) -
                _number(d['jumlahKurang']);
            return left > 0;
          }).toList();

      if (!_initialColorSynced && widget.initialReceiptId != null) {
        final selected =
            receipts.where((doc) => doc.id == widget.initialReceiptId).toList();
        if (selected.isNotEmpty) {
          final d = selected.first.data();
          final color =
              (d['warnaKeteranganSnapshot'] ?? d['warnaKeterangan'] ?? '')
                  .toString()
                  .trim();
          _initialColorSynced = true;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!mounted) return;
            _lines.first.warna.text = color;
          });
        }
      }

      return AlertDialog(
        title: const Text('Catat Pengembalian Beberapa Barang'),
        content: SizedBox(
          width: 540,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ..._lines.asMap().entries.map((entry) {
                  final i = entry.key;
                  final line = entry.value;
                  // Satu transaksi Terima boleh dipilih pada beberapa baris
                  // agar penyerahan dapat dipecah berdasarkan warna.
                  return Card(
                    child: Padding(
                      padding: const EdgeInsets.all(8),
                      child: Column(
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  'Barang ${i + 1}',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                              if (_lines.length > 1)
                                IconButton(
                                  onPressed:
                                      () => setState(
                                        () => _lines.removeAt(i).dispose(),
                                      ),
                                  icon: const Icon(Icons.delete_outline),
                                ),
                            ],
                          ),
                          DropdownButtonFormField<String>(
                            initialValue: line.receiptId,
                            isExpanded: true,
                            decoration: const InputDecoration(
                              labelText: 'Pilih transaksi Terima',
                            ),
                            items:
                                available.map((r) {
                                  final d = r.data();
                                  final left =
                                      _number(d['jumlahDiterima']) -
                                      _number(d['jumlahBarangJadi']) -
                                      _number(d['jumlahRusak']) -
                                      _number(d['jumlahKurang']);
                                  return DropdownMenuItem(
                                    value: r.id,
                                    child: Text(
                                      '${d['namaBarangSnapshot']} • ${d['warnaKeteranganSnapshot']} • ${d['ukuranSnapshot']} (sisa $left pcs)',
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  );
                                }).toList(),
                            onChanged:
                                (v) => setState(() {
                                  line.receiptId = v;
                                  final selected =
                                      available
                                          .where((r) => r.id == v)
                                          .toList();
                                  if (selected.isNotEmpty) {
                                    line.warna.text =
                                        (selected.first
                                                    .data()['warnaKeteranganSnapshot'] ??
                                                '')
                                            .toString();
                                  } else {
                                    line.warna.clear();
                                  }
                                }),
                          ),
                          TextField(
                            controller: line.warna,
                            decoration: const InputDecoration(
                              labelText:
                                  'Warna barang (isi jika belum tercatat)',
                              hintText: 'Contoh: Hitam, Navy, Cream',
                            ),
                          ),
                          Row(
                            children: [
                              Expanded(
                                child: TextField(
                                  controller: line.jadi,
                                  keyboardType: TextInputType.number,
                                  decoration: const InputDecoration(
                                    labelText: 'Layak',
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: TextField(
                                  controller: line.rusak,
                                  keyboardType: TextInputType.number,
                                  decoration: const InputDecoration(
                                    labelText: 'Rijek',
                                  ),
                                ),
                              ),
                            ],
                          ),
                          Row(
                            children: [
                              Expanded(
                                child: TextField(
                                  controller: line.kurang,
                                  keyboardType: TextInputType.number,
                                  decoration: const InputDecoration(
                                    labelText: 'Kurang',
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                            ],
                          ),
                          TextField(
                            controller: line.note,
                            decoration: const InputDecoration(
                              labelText:
                                  'Keterangan selisih (wajib jika lebih)',
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: () => setState(() => _lines.add(_SerahLine())),
                    icon: const Icon(Icons.add),
                    label: const Text('Tambah jenis barang'),
                  ),
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Tanggal pengembalian'),
                  subtitle: Text(_date(Timestamp.fromDate(_tanggal))),
                  trailing: IconButton(
                    icon: const Icon(Icons.calendar_month),
                    onPressed: () async {
                      final p = await showDatePicker(
                        context: context,
                        initialDate: _tanggal,
                        firstDate: DateTime(2020),
                        lastDate: DateTime(2100),
                      );
                      if (p != null) setState(() => _tanggal = p);
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: _saving ? null : () => Navigator.pop(context),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed:
                _saving || available.isEmpty ? null : () => _save(receipts),
            child: Text(_saving ? 'Menyimpan...' : 'Simpan Semua'),
          ),
        ],
      );
    },
  );
}

class _ExportBar extends StatelessWidget {
  const _ExportBar({
    required this.title,
    required this.onExcel,
    required this.onPdf,
    this.sortValue,
    this.onSortChanged,
  });
  final String title;
  final VoidCallback onExcel;
  final VoidCallback onPdf;
  final _UrutkanBarang? sortValue;
  final ValueChanged<_UrutkanBarang?>? onSortChanged;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(8, 8, 8, 4),
    child: Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
        ),
        if (sortValue != null)
          DropdownButton<_UrutkanBarang>(
            value: sortValue,
            isDense: true,
            underline: const SizedBox.shrink(),
            hint: const Text('Urutkan'),
            items: const [
              DropdownMenuItem(
                value: _UrutkanBarang.tanggal,
                child: Text('Tanggal'),
              ),
              DropdownMenuItem(value: _UrutkanBarang.nama, child: Text('Nama')),
              DropdownMenuItem(
                value: _UrutkanBarang.ukuran,
                child: Text('Ukuran'),
              ),
            ],
            onChanged: onSortChanged,
          ),
        OutlinedButton.icon(
          onPressed: onExcel,
          icon: const Icon(Icons.table_view),
          label: const Text('Excel'),
        ),
        const SizedBox(width: 8),
        OutlinedButton.icon(
          onPressed: onPdf,
          icon: const Icon(Icons.picture_as_pdf_outlined),
          label: const Text('PDF'),
        ),
      ],
    ),
  );
}

Future<void> _exportTable(
  String title,
  List<QueryDocumentSnapshot<Map<String, dynamic>>> docs, {
  required bool serah,
  Map<String, int> diterimaById = const {},
  required bool excel,
  required BuildContext context,
}) async {
  try {
    final headers =
        serah
            ? [
              'Tanggal',
              'Nama Barang',
              'Ukuran',
              'Diterima',
              'Layak',
              'Rijek',
              'Kurang',
              'Lebih',
              'Harga/Pcs',
              'Ongkos',
              'Keterangan',
            ]
            : [
              'Tanggal',
              'Nama Barang',
              'Ukuran',
              'Warna',
              'Diterima',
              'Barang Jadi',
              'Rijek',
              'Kurang',
              'Sisa Proses',
              'Status',
              'Keterangan',
            ];
    final rows = <List<String>>[];
    for (final doc in docs) {
      final d = doc.data();
      if (serah) {
        rows.add([
          _date(d['tanggal']),
          '${d['namaBarangSnapshot'] ?? '-'}',
          '${d['ukuranSnapshot'] ?? '-'}',
          '${diterimaById[d['penerimaanId']?.toString()] ?? 0}',
          '${_number(d['jumlahBarangJadi'])}',
          '${_number(d['jumlahRusak'])}',
          '${_number(d['jumlahKurang'])}',
          '${_number(d['jumlahLebih'] ?? d['jumlahSelisih'])}',
          '${_number(d['hargaPerPcsSnapshot'])}',
          '${_number(d['totalOngkos'])}',
          '${d['keteranganSelisih'] ?? '-'}',
        ]);
      } else {
        final warna = (d['warnaKeteranganSnapshot'] ?? '').toString();
        final received = _number(d['jumlahDiterima']);
        final accounted =
            _number(d['jumlahBarangJadi']) +
            _number(d['jumlahRusak']) +
            _number(d['jumlahKurang']);
        rows.add([
          _date(d['tanggal']),
          '${d['namaBarangSnapshot'] ?? '-'}',
          '${d['ukuranSnapshot'] ?? '-'}',
          d['warnaModeSnapshot'] == 'campur' ? 'Campur $warna' : warna,
          '${_number(d['jumlahDiterima'])}',
          '${_number(d['jumlahBarangJadi'])}',
          '${_number(d['jumlahRusak'])}',
          '${_number(d['jumlahKurang'])}',
          '${received - accounted < 0 ? 0 : received - accounted}',
          accounted >= received ? 'Selesai' : 'Proses',
          '${d['keterangan'] ?? '-'}',
        ]);
      }
    }
    final stamp = DateTime.now().toIso8601String().substring(0, 10);
    if (excel) {
      final book = xls.Excel.createExcel();
      final sheet = book['Data'];
      sheet.appendRow(headers.map((v) => xls.TextCellValue(v)).toList());
      final headerStyle = xls.CellStyle(
        bold: true,
        fontColorHex: xls.ExcelColor.white,
        backgroundColorHex: xls.ExcelColor.fromHexString('FF4B5563'),
      );
      final zebraStyle = xls.CellStyle(
        backgroundColorHex: xls.ExcelColor.fromHexString('FFF3F4F6'),
      );
      for (var column = 0; column < headers.length; column++) {
        sheet
            .cell(
              xls.CellIndex.indexByColumnRow(columnIndex: column, rowIndex: 0),
            )
            .cellStyle = headerStyle;
      }
      for (var rowIndex = 0; rowIndex < rows.length; rowIndex++) {
        final row = rows[rowIndex];
        sheet.appendRow(row.map((v) => xls.TextCellValue(v)).toList());
        if (rowIndex.isEven) {
          for (var column = 0; column < headers.length; column++) {
            sheet
                .cell(
                  xls.CellIndex.indexByColumnRow(
                    columnIndex: column,
                    rowIndex: rowIndex + 1,
                  ),
                )
                .cellStyle = zebraStyle;
          }
        }
      }
      final bytes = book.encode();
      if (bytes == null) throw StateError('Gagal membuat file Excel.');
      await FileSaver.instance.saveFile(
        name: '${serah ? 'pengembalian' : 'penerimaan'}_$stamp',
        bytes: Uint8List.fromList(bytes),
        ext: 'xlsx',
        mimeType: MimeType.microsoftExcel,
      );
    } else {
      final doc = pw.Document();
      doc.addPage(
        pw.MultiPage(
          pageFormat: PdfPageFormat.a4.landscape,
          build:
              (_) => [
                pw.Text(
                  title,
                  style: pw.TextStyle(
                    fontSize: 18,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
                pw.SizedBox(height: 12),
                pw.TableHelper.fromTextArray(
                  headers: headers,
                  data: rows,
                  headerStyle: pw.TextStyle(
                    fontWeight: pw.FontWeight.bold,
                    fontSize: 8,
                  ),
                  cellStyle: const pw.TextStyle(fontSize: 7),
                ),
              ],
        ),
      );
      await Printing.layoutPdf(onLayout: (_) => doc.save());
    }
    if (context.mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Ekspor $title berhasil dibuat.')));
    }
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Ekspor gagal: $e')));
    }
  }
}

class _TerimaEditDialog extends StatefulWidget {
  const _TerimaEditDialog({required this.id, required this.initial});
  final String id;
  final Map<String, dynamic> initial;
  @override
  State<_TerimaEditDialog> createState() => _TerimaEditDialogState();
}

class _TerimaEditDialogState extends State<_TerimaEditDialog> {
  late final TextEditingController _qty, _warna, _note;
  String? _masterId;
  String _mode = 'satu';
  late DateTime _selectedDate;
  bool _saving = false;
  @override
  void initState() {
    super.initState();
    final d = widget.initial;
    _qty = TextEditingController(text: '${_number(d['jumlahDiterima'])}');
    _warna = TextEditingController(
      text: d['warnaKeteranganSnapshot']?.toString() ?? '',
    );
    _note = TextEditingController(text: d['keterangan']?.toString() ?? '');
    _masterId = d['masterBarangId']?.toString();
    _mode = d['warnaModeSnapshot']?.toString() ?? 'satu';
    _selectedDate =
        d['tanggal'] is Timestamp
            ? (d['tanggal'] as Timestamp).toDate()
            : DateTime.now();
  }

  @override
  void dispose() {
    _qty.dispose();
    _warna.dispose();
    _note.dispose();
    _warna.dispose();
    super.dispose();
  }

  Future<void> _save(
    List<QueryDocumentSnapshot<Map<String, dynamic>>> masters,
  ) async {
    final matches = masters.where((e) => e.id == _masterId).toList();
    final qty = int.tryParse(_qty.text);
    if (matches.isEmpty || qty == null || qty <= 0) {
      _msg('Pilih barang dan jumlah yang benar.');
      return;
    }
    setState(() => _saving = true);
    try {
      await SerahTerimaService.updateTerima(
        id: widget.id,
        master: {'id': matches.first.id, ...matches.first.data()},
        jumlah: qty,
        warnaMode: _mode,
        warnaKeterangan: _warna.text,
        keterangan: _note.text,
        tanggal: _selectedDate,
      );
      if (mounted) Navigator.pop(context);
    } catch (e) {
      _msg('Koreksi gagal: $e');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _msg(String s) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s)));
  @override
  Widget build(
    BuildContext context,
  ) => StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
    stream: SerahTerimaService.watchMaster(),
    builder: (context, snapshot) {
      final masters = snapshot.data?.docs ?? [];
      final selected = masters.where((e) => e.id == _masterId).toList();
      return AlertDialog(
        title: const Text('Koreksi Penerimaan'),
        content: SizedBox(
          width: 420,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  initialValue: selected.isEmpty ? null : _masterId,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Barang / ukuran',
                  ),
                  items:
                      masters
                          .map(
                            (m) => DropdownMenuItem(
                              value: m.id,
                              child: Text(
                                '${m.data()['nama']} • ${m.data()['ukuran']}',
                              ),
                            ),
                          )
                          .toList(),
                  onChanged: (v) => setState(() => _masterId = v),
                ),
                TextField(
                  controller: _qty,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Jumlah diterima (pcs)',
                  ),
                ),
                DropdownButtonFormField<String>(
                  initialValue: _mode,
                  decoration: const InputDecoration(labelText: 'Kondisi warna'),
                  items: const [
                    DropdownMenuItem(value: 'satu', child: Text('Satu warna')),
                    DropdownMenuItem(value: 'campur', child: Text('Campur')),
                  ],
                  onChanged: (v) => setState(() => _mode = v ?? 'satu'),
                ),
                TextField(
                  controller: _warna,
                  decoration: const InputDecoration(
                    labelText: 'Keterangan warna',
                  ),
                ),
                TextField(
                  controller: _note,
                  decoration: const InputDecoration(labelText: 'Keterangan'),
                ),
                ListTile(
                  title: const Text('Tanggal'),
                  subtitle: Text(_date(Timestamp.fromDate(_selectedDate))),
                  trailing: IconButton(
                    icon: const Icon(Icons.calendar_month),
                    onPressed: () async {
                      final p = await showDatePicker(
                        context: context,
                        initialDate: _selectedDate,
                        firstDate: DateTime(2020),
                        lastDate: DateTime(2100),
                      );
                      if (p != null) setState(() => _selectedDate = p);
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: _saving ? null : () => Navigator.pop(context),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed:
                _saving || selected.isEmpty ? null : () => _save(masters),
            child: Text(_saving ? 'Menyimpan...' : 'Simpan Koreksi'),
          ),
        ],
      );
    },
  );
}

class _SerahEditDialog extends StatefulWidget {
  const _SerahEditDialog({required this.id, required this.initial});
  final String id;
  final Map<String, dynamic> initial;
  @override
  State<_SerahEditDialog> createState() => _SerahEditDialogState();
}

class _SerahEditDialogState extends State<_SerahEditDialog> {
  late final TextEditingController _good, _reject, _short, _note, _warna;
  late DateTime _selectedDate;
  bool _saving = false;
  @override
  void initState() {
    super.initState();
    final d = widget.initial;
    _good = TextEditingController(text: '${_number(d['jumlahBarangJadi'])}');
    _reject = TextEditingController(text: '${_number(d['jumlahRusak'])}');
    _short = TextEditingController(text: '${_number(d['jumlahKurang'])}');
    _note = TextEditingController(
      text: d['keteranganSelisih']?.toString() ?? '',
    );
    _warna = TextEditingController(
      text: d['warnaKeteranganSnapshot']?.toString() ?? '',
    );
    _selectedDate =
        d['tanggal'] is Timestamp
            ? (d['tanggal'] as Timestamp).toDate()
            : DateTime.now();
  }

  @override
  void dispose() {
    _good.dispose();
    _reject.dispose();
    _short.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final values =
        [
          _good,
          _reject,
          _short,
        ].map((e) => int.tryParse(e.text) ?? -1).toList();
    if (values.any((v) => v < 0) || values.every((v) => v == 0)) {
      _msg('Periksa jumlah barang.');
      return;
    }
    setState(() => _saving = true);
    try {
      await SerahTerimaService.updateSerah(
        id: widget.id,
        jumlahBarangJadi: values[0],
        jumlahRusak: values[1],
        jumlahKurang: values[2],
        keteranganSelisih: _note.text,
        warnaKeterangan: _warna.text.trim(),
        tanggal: _selectedDate,
      );
      if (mounted) Navigator.pop(context);
    } catch (e) {
      _msg('Koreksi gagal: $e');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _msg(String s) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s)));
  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Koreksi Pengembalian'),
    content: SizedBox(
      width: 420,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _good,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Barang layak'),
            ),
            TextField(
              controller: _reject,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Rijek (tetap dibayar)',
              ),
            ),
            TextField(
              controller: _short,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Kurang'),
            ),
            TextField(
              controller: _warna,
              decoration: const InputDecoration(
                labelText: 'Warna barang',
                hintText: 'Contoh: Hitam, Navy, Cream',
              ),
            ),
            TextField(
              controller: _note,
              decoration: const InputDecoration(
                labelText: 'Keterangan selisih',
              ),
            ),
            ListTile(
              title: const Text('Tanggal'),
              subtitle: Text(_date(Timestamp.fromDate(_selectedDate))),
              trailing: IconButton(
                icon: const Icon(Icons.calendar_month),
                onPressed: () async {
                  final p = await showDatePicker(
                    context: context,
                    initialDate: _selectedDate,
                    firstDate: DateTime(2020),
                    lastDate: DateTime(2100),
                  );
                  if (p != null) setState(() => _selectedDate = p);
                },
              ),
            ),
          ],
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: _saving ? null : () => Navigator.pop(context),
        child: const Text('Batal'),
      ),
      FilledButton(
        onPressed: _saving ? null : _save,
        child: Text(_saving ? 'Menyimpan...' : 'Simpan Koreksi'),
      ),
    ],
  );
}

class _MasterDialog extends StatefulWidget {
  const _MasterDialog({this.id, this.initial});

  final String? id;
  final Map<String, dynamic>? initial;

  @override
  State<_MasterDialog> createState() => _MasterDialogState();
}

class _MasterDialogState extends State<_MasterDialog> {
  late final TextEditingController _nama;
  late final TextEditingController _ukuran;
  late final TextEditingController _harga;
  late final TextEditingController _tarif;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final d = widget.initial ?? {};
    _nama = TextEditingController(text: d['nama']?.toString() ?? '');
    _ukuran = TextEditingController(text: d['ukuran']?.toString() ?? '');
    _harga = TextEditingController(text: d['hargaPerPcs']?.toString() ?? '');
    _tarif = TextEditingController(
      text: d['tarifOngkosPerPcs']?.toString() ?? '',
    );
  }

  @override
  void dispose() {
    _nama.dispose();
    _ukuran.dispose();
    _harga.dispose();
    _tarif.dispose();
    super.dispose();
  }

  void _message(String value) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(value)));
  }

  Future<void> _save() async {
    final harga = int.tryParse(_harga.text.trim());
    final tarif = int.tryParse(_tarif.text.trim());
    if (_nama.text.trim().isEmpty ||
        _ukuran.text.trim().isEmpty ||
        harga == null ||
        harga < 0 ||
        tarif == null ||
        tarif < 0) {
      _message('Lengkapi nama, ukuran, harga, dan tarif dengan benar.');
      return;
    }
    setState(() => _saving = true);
    try {
      await SerahTerimaService.saveMaster(
        id: widget.id,
        nama: _nama.text,
        ukuran: _ukuran.text,
        hargaPerPcs: harga,
        tarifOngkosPerPcs: tarif,
      );
      if (mounted) Navigator.pop(context);
    } catch (e) {
      _message('Gagal menyimpan: $e');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(
        widget.id == null ? 'Tambah Master Barang' : 'Ubah Master Barang',
      ),
      content: SizedBox(
        width: 400,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: _nama,
                decoration: const InputDecoration(labelText: 'Nama barang'),
              ),
              TextField(
                controller: _ukuran,
                decoration: const InputDecoration(labelText: 'Ukuran'),
              ),
              TextField(
                controller: _harga,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Harga per pcs (Rp)',
                ),
              ),
              TextField(
                controller: _tarif,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Tarif ongkos per pcs (Rp)',
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.pop(context),
          child: const Text('Batal'),
        ),
        FilledButton(
          onPressed: _saving ? null : _save,
          child: Text(_saving ? 'Menyimpan...' : 'Simpan'),
        ),
      ],
    );
  }
}

int _compareBarangDocs(
  QueryDocumentSnapshot<Map<String, dynamic>> a,
  QueryDocumentSnapshot<Map<String, dynamic>> b,
  _UrutkanBarang sort,
) {
  final x = a.data(), y = b.data();
  switch (sort) {
    case _UrutkanBarang.tanggal:
      final dx =
          x['tanggal'] is Timestamp
              ? (x['tanggal'] as Timestamp).toDate()
              : DateTime(1970);
      final dy =
          y['tanggal'] is Timestamp
              ? (y['tanggal'] as Timestamp).toDate()
              : DateTime(1970);
      return dy.compareTo(dx);
    case _UrutkanBarang.nama:
      return (x['namaBarangSnapshot'] ?? '').toString().toLowerCase().compareTo(
        (y['namaBarangSnapshot'] ?? '').toString().toLowerCase(),
      );
    case _UrutkanBarang.ukuran:
      return (x['ukuranSnapshot'] ?? '').toString().toLowerCase().compareTo(
        (y['ukuranSnapshot'] ?? '').toString().toLowerCase(),
      );
  }
}

class _ExcelTable extends StatelessWidget {
  const _ExcelTable({required this.columns, required this.rows});

  final List<DataColumn> columns;
  final List<DataRow> rows;

  @override
  Widget build(BuildContext context) {
    final borderColor = Theme.of(context).dividerColor;
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 80),
      child: Container(
        decoration: BoxDecoration(
          border: Border.all(color: borderColor),
          borderRadius: BorderRadius.circular(6),
        ),
        child: SingleChildScrollView(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: DataTable(
              headingRowHeight: 34,
              border: TableBorder.all(color: borderColor, width: 0.7),
              headingRowColor: WidgetStatePropertyAll(const Color(0xFF4B5563)),
              headingTextStyle: Theme.of(context).textTheme.labelLarge
                  ?.copyWith(fontWeight: FontWeight.bold, color: Colors.white),
              dataRowMinHeight: 30,
              dataRowMaxHeight: 34,
              columnSpacing: 22,
              horizontalMargin: 12,
              columns: columns,
              rows: rows,
            ),
          ),
        ),
      ),
    );
  }
}

class _EmptyView extends StatelessWidget {
  const _EmptyView({required this.title, required this.message});
  final String title;
  final String message;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.inventory_2_outlined, size: 48),
          const SizedBox(height: 12),
          Text(title, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 6),
          Text(message, textAlign: TextAlign.center),
        ],
      ),
    ),
  );
}

class _ErrorView extends StatelessWidget {
  const _ErrorView({required this.message});
  final String message;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Text('Gagal memuat data: $message', textAlign: TextAlign.center),
    ),
  );
}

Map<String, int> _sumQuantityByName(
  Iterable<QueryDocumentSnapshot<Map<String, dynamic>>> docs,
  String quantityField,
) {
  final totals = <String, int>{};
  for (final doc in docs) {
    final data = doc.data();
    final name = (data['namaBarangSnapshot'] ?? '').toString().trim();
    if (name.isEmpty) continue;
    totals.update(
      name,
      (total) => total + _number(data[quantityField]),
      ifAbsent: () => _number(data[quantityField]),
    );
  }
  return totals;
}

DateTime _startOfCurrentWeekSunday(DateTime date) {
  final today = DateTime(date.year, date.month, date.day);
  return today.subtract(Duration(days: date.weekday % 7));
}

int _number(dynamic value) => value is num ? value.toInt() : 0;

String _rupiah(int value) => formatRupiah(value);

String _date(dynamic value) {
  if (value is Timestamp) {
    final d = value.toDate().toLocal();
    return '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
  }
  return '-';
}

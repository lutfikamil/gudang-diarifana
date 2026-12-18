import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';

import '../services/auth_service.dart';
import '../services/firestore_service.dart';
import 'barang_page.dart';
import 'terima_page.dart';
import 'serah_page.dart';
import 'laporan_page.dart';
import 'pengaturan_page.dart';
import '../auth/login_page.dart';
import '../services/firestore_helper.dart';
import '../utils/role_helper.dart';

class DashboardPage extends StatefulWidget {
  const DashboardPage({super.key});
  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  late final _barangStream = FirestoreService.getBarang();
  late final _penyerahanStream = FirestoreService.getPenyerahanKonveksi();
  String? role;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadRole();
    });
  }

  void _loadRole() {
    setState(() {
      role = AuthService.role ?? 'user';
    });
  }

  @override
  Widget build(BuildContext context) {
    if (role == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            const Text('Dashboard'),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: Colors.orange.withValues(alpha: 0.8),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                AuthService.role?.toUpperCase() ?? '',
                style: const TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
            ),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: Center(
              child: Text(
                AuthService.currentUser?.displayName ?? 'User',
                style: const TextStyle(fontSize: 13),
              ),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: () async {
              await AuthService.logout();

              Navigator.pushAndRemoveUntil(
                !context.mounted ? context : context,
                MaterialPageRoute(builder: (_) => LoginPage()),
                (_) => false,
              );
            },
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),

        children: [
          _ringkasanPersediaan(),
          const SizedBox(height: 16),
          _menu(context, "Stok Barang", BarangPage()),

          if (canAccess(role!, ['admin', 'staff']))
            _menu(context, "Terima Barang", BarangMasukPage()),

          if (canAccess(role!, ['admin', 'staff']))
            _menu(context, "Serahkan Barang ke Konveksi", BarangKeluarPage()),

          if (canAccess(role!, ['admin', 'staff']))
            _menu(context, "Laporan", LaporanPage()),

          _menu(context, "Pengaturan", const PengaturanPage()),
        ],
      ),
    );
  }

  Widget _ringkasanPersediaan() {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: _barangStream,
      builder: (context, barangSnapshot) {
        if (barangSnapshot.hasError) {
          return _ringkasanError(
            'Gagal memuat stok gudang',
            barangSnapshot.error,
          );
        }
        if (barangSnapshot.connectionState == ConnectionState.waiting &&
            !barangSnapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }

        return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: _penyerahanStream,
          builder: (context, penyerahanSnapshot) {
            if (penyerahanSnapshot.hasError) {
              return _ringkasanError(
                'Gagal memuat barang di konveksi',
                penyerahanSnapshot.error,
              );
            }
            if (penyerahanSnapshot.connectionState == ConnectionState.waiting &&
                !penyerahanSnapshot.hasData) {
              return const Center(child: CircularProgressIndicator());
            }

            try {
              final totalStok = _totalStokDalamPcs(
                barangSnapshot.data?.docs ?? [],
              );
              final totalDiKonveksi = _totalBarangDiKonveksiDalamPcs(
                penyerahanSnapshot.data?.docs ?? [],
              );
              final formatter = NumberFormat.decimalPattern('id_ID');

              return Wrap(
                spacing: 12,
                runSpacing: 12,
                children: [
                  _ringkasanCard(
                    title: 'Proses di Konveksi',
                    value: '${formatter.format(totalDiKonveksi)} pcs',
                    subtitle: 'Sisa',
                    icon: Icons.local_shipping_outlined,
                    color: Colors.deepOrange,
                  ),
                  _ringkasanCard(
                    title: 'Stok di Gudang',
                    value: '${formatter.format(totalStok)} pcs',
                    subtitle: 'Seluruh stok',
                    icon: Icons.inventory_2_outlined,
                    color: Colors.blue,
                  ),
                ],
              );
            } on ArgumentError catch (error) {
              return _ringkasanError('Satuan barang tidak valid', error);
            } on FormatException catch (error) {
              return _ringkasanError('Data jumlah barang tidak valid', error);
            }
          },
        );
      },
    );
  }

  num _totalStokDalamPcs(
    List<QueryDocumentSnapshot<Map<String, dynamic>>> docs,
  ) {
    var total = 0.0;
    for (final doc in docs) {
      final data = doc.data();
      final stok = data['stok'] ?? 0;
      if (stok is! num) {
        throw FormatException('Stok pada ${doc.id} bukan angka.');
      }
      total += _konversiKePcs(stok, data['satuan'] ?? 'pcs');
    }
    return total == total.roundToDouble() ? total.toInt() : total;
  }

  num _totalBarangDiKonveksiDalamPcs(
    List<QueryDocumentSnapshot<Map<String, dynamic>>> docs,
  ) {
    var total = 0.0;
    for (final doc in docs) {
      final data = doc.data();
      if (data['status'] == 'selesai' ||
          data['status'] == 'diterima' ||
          data['diterimaAt'] is Timestamp) {
        continue;
      }

      final jumlah = data['jumlah'] ?? 0;
      final jumlahDiterima = data['jumlahDiterima'] ?? 0;
      if (jumlah is! num || jumlahDiterima is! num) {
        throw FormatException('Jumlah penyerahan pada ${doc.id} bukan angka.');
      }
      final sisa = (jumlah - jumlahDiterima).clamp(0, jumlah);
      total += _konversiKePcs(sisa, data['satuan'] ?? 'pcs');
    }
    return total == total.roundToDouble() ? total.toInt() : total;
  }

  num _konversiKePcs(num jumlah, dynamic satuan) {
    if (satuan is! String) {
      throw ArgumentError.value(satuan, 'satuan', 'Satuan harus berupa teks.');
    }
    return FirestoreHelper.convertQuantity(
      jumlah,
      fromUnit: satuan,
      toUnit: 'pcs',
    );
  }

  Widget _ringkasanError(String message, Object? error) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Text('$message: $error'),
      ),
    );
  }

  Widget _ringkasanCard({
    required String title,
    required String value,
    required String subtitle,
    required IconData icon,
    required Color color,
  }) {
    return SizedBox(
      width:
          MediaQuery.sizeOf(context).width < 340
              ? MediaQuery.sizeOf(context).width - 48
              : 280,
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              CircleAvatar(
                backgroundColor: color.withValues(alpha: 0.12),
                foregroundColor: color,
                child: Icon(icon),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: Theme.of(context).textTheme.bodyMedium),
                    const SizedBox(height: 4),
                    Text(
                      value,
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(
                      subtitle,
                      style: Theme.of(context).textTheme.bodySmall,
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

  Widget _menu(BuildContext context, String title, Widget page) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: ElevatedButton(
        style: ElevatedButton.styleFrom(
          padding: const EdgeInsets.symmetric(vertical: 14),
        ),
        child: Text(title),
        onPressed: () {
          Navigator.push(context, MaterialPageRoute(builder: (_) => page));
        },
      ),
    );
  }
}

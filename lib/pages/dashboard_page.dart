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
          if (!AuthService.isKonveksi()) _ringkasanPersediaan(),
          const SizedBox(height: 20),
          Text(
            'Menu Utama',
            style: Theme.of(
              context,
            ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 4),
          Text(
            'Pilih menu untuk mulai mengelola gudang.',
            style: Theme.of(
              context,
            ).textTheme.bodyMedium?.copyWith(color: Colors.grey.shade600),
          ),
          const SizedBox(height: 14),
          _menuGrid(context),
        ],
      ),
    );
  }

  Widget _menuGrid(BuildContext context) {
    final menus = [
      if (canAccess(role!, ['owner', 'admin', 'staff', 'konveksi']))
        _DashboardMenu(
          title: 'Terima Barang Dari Konveksi',
          icon: Icons.add_box_outlined,
          color: Colors.green,
          page: BarangMasukPage(),
        ),
      if (canAccess(role!, ['owner', 'admin', 'staff', 'konveksi']))
        _DashboardMenu(
          title:
              AuthService.isKonveksi()
                  ? 'Riwayat Penyerahan Saya'
                  : 'Serahkan Barang ke Konveksi',
          icon: Icons.local_shipping_outlined,
          color: Colors.deepOrange,
          page: BarangKeluarPage(),
        ),
      if (!AuthService.isKonveksi())
        _DashboardMenu(
          title: 'Stok Barang',
          icon: Icons.inventory_2_outlined,
          color: Colors.blue,
          page: BarangPage(),
        ),
      if (canAccess(role!, ['owner', 'admin', 'staff']))
        _DashboardMenu(
          title: 'Laporan',
          icon: Icons.bar_chart_rounded,
          color: Colors.purple,
          page: LaporanPage(),
        ),
      if (!AuthService.isKonveksi())
        _DashboardMenu(
          title: 'Pengaturan',
          icon: Icons.settings_outlined,
          color: Colors.teal,
          page: const PengaturanPage(),
        ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final crossAxisCount =
            width < 600
                ? 2
                : width < 900
                ? 3
                : 6;

        return GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: menus.length,
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: crossAxisCount,
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
            childAspectRatio: 1,
          ),
          itemBuilder: (context, index) {
            final menu = menus[index];
            return Card(
              clipBehavior: Clip.antiAlias,
              elevation: 2,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
                side: BorderSide(color: menu.color.withValues(alpha: 0.12)),
              ),
              child: InkWell(
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => menu.page),
                  );
                },
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        width: 52,
                        height: 52,
                        decoration: BoxDecoration(
                          color: menu.color.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Icon(menu.icon, color: menu.color, size: 28),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        menu.title,
                        textAlign: TextAlign.center,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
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
}

class _DashboardMenu {
  const _DashboardMenu({
    required this.title,
    required this.icon,
    required this.color,
    required this.page,
  });

  final String title;
  final IconData icon;
  final Color color;
  final Widget page;
}

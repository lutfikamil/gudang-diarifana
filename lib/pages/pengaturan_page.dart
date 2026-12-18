import 'package:material_ui/material_ui.dart';

import '../services/auth_service.dart';
import '../utils/role_helper.dart';
import 'profile_page.dart';
import 'user_management_page.dart';
import 'pengaturan_kategori_page.dart';

class PengaturanPage extends StatelessWidget {
  const PengaturanPage({super.key});

  @override
  Widget build(BuildContext context) {
    if (AuthService.isKonveksi()) {
      return const Scaffold(
        body: Center(child: Text('Anda tidak punya akses')),
      );
    }

    final role = AuthService.role ?? 'user';
    final canManageUsers = canAccess(role, ['admin', 'owner']);
    final canManageCategories = canAccess(role, ['admin', 'owner']);

    return Scaffold(
      appBar: AppBar(title: const Text('Pengaturan')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _sectionTitle('Akun'),
          Card(
            child: ListTile(
              leading: const CircleAvatar(child: Icon(Icons.person_outline)),
              title: const Text('Profil'),
              subtitle: const Text('Informasi akun dan ubah password'),
              trailing: const Icon(Icons.chevron_right),
              onTap:
                  () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const ProfilePage()),
                  ),
            ),
          ),
          if (canManageUsers || canManageCategories) ...[
            const SizedBox(height: 20),
            _sectionTitle('Administrasi'),
          ],
          if (canManageUsers)
            Card(
              child: ListTile(
                leading: const Icon(Icons.manage_accounts_outlined),
                title: const Text('Manajemen Pengguna'),
                subtitle: const Text('Persetujuan, peran, dan status pengguna'),
                trailing: const Icon(Icons.chevron_right),
                onTap:
                    () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const UserManagementPage(),
                      ),
                    ),
              ),
            ),
          if (canManageCategories)
            Card(
              child: ListTile(
                leading: const Icon(Icons.category_outlined),
                title: const Text('Pengaturan Kategori Barang'),
                subtitle: const Text('Tambah, ubah, dan hapus kategori barang'),
                trailing: const Icon(Icons.chevron_right),
                onTap:
                    () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const PengaturanKategoriPage(),
                      ),
                    ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _sectionTitle(String title) => Padding(
    padding: const EdgeInsets.only(left: 4, bottom: 8),
    child: Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
  );
}

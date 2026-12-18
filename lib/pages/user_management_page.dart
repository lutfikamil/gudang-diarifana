import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';

import '../auth/login_page.dart';
import '../services/auth_service.dart';

class UserManagementPage extends StatefulWidget {
  const UserManagementPage({super.key});

  @override
  State<UserManagementPage> createState() => _UserManagementPageState();
}

class _UserManagementPageState extends State<UserManagementPage> {
  static const _roles = [
    'owner',
    'admin',
    'staff',
    'konveksi',
  ];

  final _users = FirebaseFirestore.instance.collection('users');
  bool get _isAdmin => AuthService.isOwner();

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _approveUser(
    QueryDocumentSnapshot<Map<String, dynamic>> user,
  ) async {
    try {
      await user.reference.update({
        'status': 'approved',
        'active': true,
        'approvedAt': FieldValue.serverTimestamp(),
        'approvedBy': AuthService.currentUser?.uid,
      });
      _showMessage('Pendaftaran pengguna disetujui');
    } catch (error) {
      _showMessage('Gagal menyetujui pendaftaran: $error');
    }
  }

  Future<void> _rejectUser(
    QueryDocumentSnapshot<Map<String, dynamic>> user,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder:
          (context) => AlertDialog(
            title: const Text('Tolak pendaftaran?'),
            content: Text(
              'Pendaftaran ${user.data()['email'] ?? user.id} akan ditolak dan tidak dapat mengakses aplikasi.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Batal'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Tolak'),
              ),
            ],
          ),
    );
    if (confirmed != true) return;
    try {
      await user.reference.update({
        'status': 'rejected',
        'active': false,
        'rejectedAt': FieldValue.serverTimestamp(),
        'rejectedBy': AuthService.currentUser?.uid,
      });
      _showMessage('Pendaftaran pengguna ditolak');
    } catch (error) {
      _showMessage('Gagal menolak pendaftaran: $error');
    }
  }

  Future<void> _editUser(
    QueryDocumentSnapshot<Map<String, dynamic>> user,
  ) async {
    final nameController = TextEditingController(
      text: user.data()['name'] as String? ?? '',
    );
    final existingRole = user.data()['role'] as String? ?? '';
    String? role = _roles.contains(existingRole) ? existingRole : null;

    final changes = await showDialog<Map<String, dynamic>>(
      context: context,
      builder:
          (context) => StatefulBuilder(
            builder:
                (context, setDialogState) => AlertDialog(
                  title: const Text('Edit pengguna'),
                  content: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      TextField(
                        controller: nameController,
                        decoration: const InputDecoration(labelText: 'Nama'),
                      ),
                      const SizedBox(height: 12),
                      DropdownButtonFormField<String>(
                        initialValue: role,
                        decoration: const InputDecoration(labelText: 'Peran'),
                        hint: const Text('Pilih peran'),
                        items:
                            _roles
                                .map(
                                  (item) => DropdownMenuItem(
                                    value: item,
                                    child: Text(item),
                                  ),
                                )
                                .toList(),
                        onChanged: (value) {
                          if (value != null) setDialogState(() => role = value);
                        },
                      ),
                    ],
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('Batal'),
                    ),
                    FilledButton(
                      onPressed:
                          role == null
                              ? null
                              : () => Navigator.pop(context, {
                                  'name': nameController.text.trim(),
                                  'role': role,
                                  'active': true,
                                }),
                      child: const Text('Simpan'),
                    ),
                  ],
                ),
          ),
    );
    nameController.dispose();

    if (changes == null) return;
    final currentRole = user.data()['role'] as String? ?? 'user';
    if (['admin', 'owner'].contains(currentRole) &&
        !['admin', 'owner'].contains(changes['role'])) {
      final admins =
          await _users.where('role', whereIn: ['admin', 'owner']).get();
      final activeAdmins =
          admins.docs.where((doc) => doc.data()['active'] != false).toList();
      if (activeAdmins.length <= 1) {
        _showMessage(
          'Jadikan pengguna lain admin sebelum menurunkan admin terakhir.',
        );
        return;
      }
    }
    try {
      await user.reference.update(changes);
      if (user.id == AuthService.currentUser?.uid) {
        await AuthService.restoreSession();
        if (!AuthService.isOwner() && mounted) Navigator.of(context).pop();
      }
      _showMessage('Profil pengguna diperbarui');
    } catch (error) {
      _showMessage('Gagal memperbarui pengguna: $error');
    }
  }

  Future<void> _deleteUser(
    QueryDocumentSnapshot<Map<String, dynamic>> user,
  ) async {
    if (user.data()['active'] == false) {
      await user.reference.update({'active': true});
      _showMessage('Pengguna diaktifkan kembali');
      return;
    }

    final admins =
        await _users.where('role', whereIn: ['admin', 'owner']).get();
    final activeAdmins =
        admins.docs.where((doc) => doc.data()['active'] != false).toList();
    if (['admin', 'owner'].contains(user.data()['role']) &&
        activeAdmins.length <= 1) {
      _showMessage(
        'Jadikan pengguna lain admin sebelum menghapus admin terakhir.',
      );
      return;
    }

    if (!mounted) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder:
          (context) => AlertDialog(
            title: const Text('Hapus profil pengguna?'),
            content: Text(
              'Profil ${user.data()['email'] ?? user.id} akan dihapus. Akun Firebase tetap ada, tetapi akses aplikasi dicabut.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Batal'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Hapus profil'),
              ),
            ],
          ),
    );
    if (confirmed != true) return;

    try {
      final deletingCurrentUser = user.id == AuthService.currentUser?.uid;
      await user.reference.delete();
      if (deletingCurrentUser) {
        await AuthService.logout();
        if (mounted) {
          Navigator.of(context).pushAndRemoveUntil(
            MaterialPageRoute(builder: (_) => const LoginPage()),
            (_) => false,
          );
        }
        return;
      }
      _showMessage('Profil pengguna dihapus');
    } catch (error) {
      _showMessage('Gagal menghapus pengguna: $error');
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_isAdmin) {
      return const Scaffold(
        body: Center(child: Text('Anda tidak punya akses')),
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Manajemen Pengguna')),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: _users.orderBy('createdAt', descending: true).snapshots(),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(
              child: Text('Gagal memuat pengguna: ${snapshot.error}'),
            );
          }
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.data!.docs.isEmpty) {
            return const Center(child: Text('Belum ada pengguna'));
          }

          return ListView(
            children:
                snapshot.data!.docs.map((user) {
                  final data = user.data();
                  final status = data['status'] as String? ?? 'approved';
                  final isPending = status == 'pending';
                  final isRejected = status == 'rejected';
                  return ListTile(
                    leading: Icon(
                      isPending
                          ? Icons.hourglass_top
                          : isRejected
                          ? Icons.block
                          : Icons.account_circle_outlined,
                      color:
                          isPending
                              ? Colors.orange
                              : isRejected
                              ? Colors.red
                              : null,
                    ),
                    title: Text(
                      data['name'] as String? ??
                          data['email'] as String? ??
                          user.id,
                    ),
                    subtitle: Text(
                      '${data['email'] ?? ''} • ${data['role'] ?? 'user'}'
                      ' • ${isPending
                          ? 'menunggu persetujuan'
                          : isRejected
                          ? 'ditolak'
                          : data['active'] == false
                          ? 'nonaktif'
                          : 'disetujui'}',
                    ),
                    trailing: PopupMenuButton<String>(
                      onSelected: (action) {
                        if (action == 'approve') _approveUser(user);
                        if (action == 'reject') _rejectUser(user);
                        if (action == 'edit') _editUser(user);
                        if (action == 'delete') _deleteUser(user);
                      },
                      itemBuilder:
                          (context) => [
                            if (isPending || isRejected) ...[
                              const PopupMenuItem(
                                value: 'approve',
                                child: Text('Setujui pendaftaran'),
                              ),
                              const PopupMenuItem(
                                value: 'reject',
                                child: Text('Tolak pendaftaran'),
                              ),
                            ] else ...[
                              const PopupMenuItem(
                                value: 'edit',
                                child: Text('Edit pengguna'),
                              ),
                              PopupMenuItem(
                                value: 'delete',
                                child: Text(
                                  data['active'] == false
                                      ? 'Aktifkan'
                                      : 'Hapus profil',
                                ),
                              ),
                            ],
                          ],
                    ),
                  );
                }).toList(),
          );
        },
      ),
    );
  }
}
